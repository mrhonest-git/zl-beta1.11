/*
  # Update Chat System: Remove Global, Add DMs

  ## Overview
  Replace global chat with direct messaging system. Keep clan chat.

  ## Changes
  
  ### 1. Clean up existing data
    - Delete all GLOBAL messages (they're no longer supported)
  
  ### 2. Update chat_messages table
    - Change channel_type to support 'CLAN' and 'DM'
    - Add recipient_id for DM messages
    - Update indexes for DM queries
  
  ### 3. Create player_presence table
    - Track online status
    - Last activity timestamp
    - Online status computed as within 10 minutes of activity
  
  ### 4. Update RLS policies
    - DMs: users can only see messages they sent or received
    - Clan chat: remains unchanged

  ## Security
    - All DM reads restricted to sender and recipient
    - Presence updates via RPC only
*/

-- Delete all global messages (no longer supported)
DELETE FROM chat_messages WHERE channel_type = 'GLOBAL';

-- Drop old constraint
ALTER TABLE chat_messages 
  DROP CONSTRAINT IF EXISTS chat_messages_channel_type_check;

-- Add new constraint with DM support
ALTER TABLE chat_messages
  ADD CONSTRAINT chat_messages_channel_type_check 
  CHECK (channel_type IN ('CLAN', 'DM'));

-- Add recipient_id for DMs
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'chat_messages' AND column_name = 'recipient_id'
  ) THEN
    ALTER TABLE chat_messages ADD COLUMN recipient_id uuid REFERENCES players(id) ON DELETE CASCADE;
  END IF;
END $$;

-- Add recipient_username for snapshot
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'chat_messages' AND column_name = 'recipient_username'
  ) THEN
    ALTER TABLE chat_messages ADD COLUMN recipient_username text;
  END IF;
END $$;

-- Create indexes for DM queries
CREATE INDEX IF NOT EXISTS idx_chat_messages_dm_user1 
  ON chat_messages(user_id, recipient_id, created_at DESC) 
  WHERE channel_type = 'DM';

CREATE INDEX IF NOT EXISTS idx_chat_messages_dm_user2 
  ON chat_messages(recipient_id, user_id, created_at DESC) 
  WHERE channel_type = 'DM';

-- Create player_presence table
CREATE TABLE IF NOT EXISTS player_presence (
  player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
  last_activity timestamptz NOT NULL DEFAULT now()
);

-- Create index on online status
CREATE INDEX IF NOT EXISTS idx_player_presence_online 
  ON player_presence(last_activity DESC);

-- Enable RLS on presence table
ALTER TABLE player_presence ENABLE ROW LEVEL SECURITY;

-- Anyone can view online status
CREATE POLICY "Anyone can view player presence"
  ON player_presence FOR SELECT
  TO authenticated
  USING (true);

-- No direct inserts/updates
CREATE POLICY "No direct presence inserts"
  ON player_presence FOR INSERT
  TO authenticated
  WITH CHECK (false);

CREATE POLICY "No direct presence updates"
  ON player_presence FOR UPDATE
  TO authenticated
  USING (false);

-- Drop old global chat policy
DROP POLICY IF EXISTS "Anyone can view global chat messages" ON chat_messages;

-- Add DM policies
CREATE POLICY "Users can view their DMs"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (
    channel_type = 'DM' 
    AND (user_id = auth.uid() OR recipient_id = auth.uid())
  );

-- Update presence function
CREATE OR REPLACE FUNCTION update_player_presence(p_player_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO player_presence (player_id, last_activity)
  VALUES (p_player_id, now())
  ON CONFLICT (player_id) 
  DO UPDATE SET last_activity = now();
END;
$$;

-- Get online players function
CREATE OR REPLACE FUNCTION get_online_players()
RETURNS TABLE (
  player_id uuid,
  username text,
  faction text,
  clan_name text,
  last_activity timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id,
    p.username,
    p.faction,
    c.name as clan_name,
    pr.last_activity
  FROM players p
  LEFT JOIN clan_members cm ON cm.player_id = p.id
  LEFT JOIN clans c ON c.id = cm.clan_id
  INNER JOIN player_presence pr ON pr.player_id = p.id
  WHERE now() - pr.last_activity < interval '10 minutes'
  ORDER BY pr.last_activity DESC;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION update_player_presence(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION get_online_players() TO authenticated;