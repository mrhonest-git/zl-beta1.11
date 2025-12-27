/*
  # Add Clan Chat Unread Message Tracking

  1. New Tables
    - `clan_chat_reads` - Tracks the last message each player has read in their clan chat
      - `player_id` (uuid, references players)
      - `clan_id` (uuid, references clans)
      - `last_read_message_id` (bigint, references clan_chat)
      - `last_read_at` (timestamptz)

  2. Functions
    - `get_clan_chat_unread_count()` - Returns the count of unread clan chat messages
    - `mark_clan_chat_as_read()` - Marks clan chat as read up to the latest message

  3. Security
    - Enable RLS on clan_chat_reads table
    - Players can only read/update their own read status
*/

-- Create clan_chat_reads table
CREATE TABLE IF NOT EXISTS clan_chat_reads (
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  last_read_message_id bigint,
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

-- Function: Get unread clan chat message count
CREATE OR REPLACE FUNCTION get_clan_chat_unread_count()
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_last_read_id bigint;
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
    FROM clan_chat
    WHERE clan_id = v_clan_id
      AND player_id != v_player_id;
  ELSE
    -- Count messages after the last read message, excluding own
    SELECT COUNT(*)
    INTO v_unread_count
    FROM clan_chat
    WHERE clan_id = v_clan_id
      AND id > v_last_read_id
      AND player_id != v_player_id;
  END IF;

  RETURN COALESCE(v_unread_count, 0);
END;
$$;

-- Function: Mark clan chat as read
CREATE OR REPLACE FUNCTION mark_clan_chat_as_read()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_latest_message_id bigint;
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

  -- Get the latest message ID in the clan chat
  SELECT MAX(id) INTO v_latest_message_id
  FROM clan_chat
  WHERE clan_id = v_clan_id;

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