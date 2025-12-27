/*
  # Update Clan Chat Unread Tracking for chat_messages Table

  1. Changes
    - Drop functions that reference clan_chat table
    - Create new functions that work with chat_messages table
    - Update clan_chat_reads to reference chat_messages instead

  2. Functions
    - `get_clan_chat_unread_count()` - Returns count of unread clan messages from chat_messages table
    - `mark_clan_chat_as_read()` - Marks clan messages as read in chat_messages table
*/

-- Drop old functions
DROP FUNCTION IF EXISTS get_clan_chat_unread_count();
DROP FUNCTION IF EXISTS mark_clan_chat_as_read();

-- Drop and recreate clan_chat_reads with correct reference
DROP TABLE IF EXISTS clan_chat_reads CASCADE;

CREATE TABLE IF NOT EXISTS clan_chat_reads (
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  last_read_message_id uuid,
  last_read_at timestamptz DEFAULT now(),
  PRIMARY KEY (player_id, clan_id)
);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_clan_chat_reads_player_id ON clan_chat_reads(player_id);
CREATE INDEX IF NOT EXISTS idx_clan_chat_reads_clan_id ON clan_chat_reads(clan_id);

-- Enable RLS
ALTER TABLE clan_chat_reads ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Players can view own read status"
  ON clan_chat_reads
  FOR SELECT
  TO authenticated
  USING (player_id = auth.uid());

CREATE POLICY "Players can insert own read status"
  ON clan_chat_reads
  FOR INSERT
  TO authenticated
  WITH CHECK (player_id = auth.uid());

CREATE POLICY "Players can update own read status"
  ON clan_chat_reads
  FOR UPDATE
  TO authenticated
  USING (player_id = auth.uid())
  WITH CHECK (player_id = auth.uid());

-- Function: Get unread clan chat message count from chat_messages
CREATE OR REPLACE FUNCTION get_clan_chat_unread_count()
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_last_read_id uuid;
  v_unread_count bigint;
BEGIN
  -- Get the player's ID
  SELECT id INTO v_player_id
  FROM players
  WHERE id = auth.uid();

  IF v_player_id IS NULL THEN
    RETURN 0;
  END IF;

  -- Get the player's clan
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = v_player_id;

  IF v_clan_id IS NULL THEN
    RETURN 0;
  END IF;

  -- Get the last read message ID
  SELECT last_read_message_id INTO v_last_read_id
  FROM clan_chat_reads
  WHERE player_id = v_player_id AND clan_id = v_clan_id;

  -- Count unread messages (messages after the last read message, excluding own messages)
  IF v_last_read_id IS NULL THEN
    -- Never read any messages, count all messages except own
    SELECT COUNT(*)
    INTO v_unread_count
    FROM chat_messages
    WHERE clan_id = v_clan_id
      AND channel_type = 'CLAN'
      AND user_id != v_player_id
      AND is_deleted = false;
  ELSE
    -- Count messages after the last read message, excluding own
    SELECT COUNT(*)
    INTO v_unread_count
    FROM chat_messages
    WHERE clan_id = v_clan_id
      AND channel_type = 'CLAN'
      AND created_at > (SELECT created_at FROM chat_messages WHERE id = v_last_read_id)
      AND user_id != v_player_id
      AND is_deleted = false;
  END IF;

  RETURN COALESCE(v_unread_count, 0);
END;
$$;

-- Function: Mark clan chat as read in chat_messages
CREATE OR REPLACE FUNCTION mark_clan_chat_as_read()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_latest_message_id uuid;
BEGIN
  -- Get the player's ID
  SELECT id INTO v_player_id
  FROM players
  WHERE id = auth.uid();

  IF v_player_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Player not found');
  END IF;

  -- Get the player's clan
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = v_player_id;

  IF v_clan_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Not in a clan');
  END IF;

  -- Get the latest message ID in the clan chat from chat_messages
  SELECT id INTO v_latest_message_id
  FROM chat_messages
  WHERE clan_id = v_clan_id
    AND channel_type = 'CLAN'
  ORDER BY created_at DESC
  LIMIT 1;

  -- Upsert the read status
  INSERT INTO clan_chat_reads (player_id, clan_id, last_read_message_id, last_read_at)
  VALUES (v_player_id, v_clan_id, v_latest_message_id, now())
  ON CONFLICT (player_id, clan_id)
  DO UPDATE SET
    last_read_message_id = v_latest_message_id,
    last_read_at = now();

  RETURN json_build_object('success', true);
END;
$$;