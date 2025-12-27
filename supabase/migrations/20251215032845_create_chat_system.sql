/*
  # Chat System Implementation

  ## Overview
  Text-first chat system with Global and Clan channels, inspired by early-2000s browser RPGs.

  ## 1. New Tables
    
  ### `chat_messages`
    - `id` (uuid, primary key)
    - `created_at` (timestamptz) - Message timestamp
    - `user_id` (uuid, references players) - Message author
    - `username` (text) - Snapshot of sender name at time of message
    - `clan_name` (text, nullable) - Snapshot of clan name for display
    - `channel_type` (text) - 'GLOBAL' or 'CLAN'
    - `clan_id` (uuid, nullable, references clans) - Required for CLAN channel
    - `message` (text) - Message content (max 240 chars)
    - `is_deleted` (boolean) - Soft delete flag
    - `deleted_by` (uuid, nullable) - Who deleted the message
    
  ### `chat_blocked_terms`
    - `id` (serial, primary key)
    - `term` (text, unique) - Blocked word/phrase
    - `created_at` (timestamptz)

  ## 2. Features
    - Global chat: all authenticated users can read and post
    - Clan chat: only clan members can read and post to their clan
    - Rate limiting: 1 message per 3 seconds per user
    - Message length: max 240 characters
    - Pagination: last 50 messages, with "Load older" button
    - Soft delete: messages can be deleted by author (within 5 min), clan officers, or admins

  ## 3. Security
    - Enable RLS on all chat tables
    - All writes must go through RPCs (no direct client writes)
    - Global chat readable by all authenticated users
    - Clan chat readable only by clan members
*/

-- Create chat_messages table
CREATE TABLE IF NOT EXISTS chat_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  user_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  username text NOT NULL,
  clan_name text,
  channel_type text NOT NULL CHECK (channel_type IN ('GLOBAL', 'CLAN')),
  clan_id uuid REFERENCES clans(id) ON DELETE CASCADE,
  message text NOT NULL CHECK (length(message) > 0 AND length(message) <= 240),
  is_deleted boolean NOT NULL DEFAULT false,
  deleted_by uuid REFERENCES players(id) ON DELETE SET NULL
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_chat_messages_created_at ON chat_messages(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_global ON chat_messages(channel_type, created_at DESC) WHERE channel_type = 'GLOBAL';
CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_clan ON chat_messages(clan_id, created_at DESC) WHERE channel_type = 'CLAN';
CREATE INDEX IF NOT EXISTS idx_chat_messages_user_id ON chat_messages(user_id);

-- Create chat_blocked_terms table
CREATE TABLE IF NOT EXISTS chat_blocked_terms (
  id serial PRIMARY KEY,
  term text UNIQUE NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Seed with some placeholder blocked terms
INSERT INTO chat_blocked_terms (term) VALUES
  ('spam'),
  ('scam'),
  ('cheat')
ON CONFLICT (term) DO NOTHING;

-- Enable RLS
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE chat_blocked_terms ENABLE ROW LEVEL SECURITY;

-- RLS Policies for chat_messages
-- Global chat: all authenticated users can read
CREATE POLICY "Anyone can view global chat messages"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (channel_type = 'GLOBAL');

-- Clan chat: only clan members can read their clan's messages
CREATE POLICY "Clan members can view their clan chat"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (
    channel_type = 'CLAN' 
    AND clan_id IN (
      SELECT clan_id FROM clan_members WHERE player_id = auth.uid()
    )
  );

-- No direct inserts/updates/deletes (must use RPCs)
CREATE POLICY "No direct inserts"
  ON chat_messages FOR INSERT
  TO authenticated
  WITH CHECK (false);

CREATE POLICY "No direct updates"
  ON chat_messages FOR UPDATE
  TO authenticated
  USING (false);

CREATE POLICY "No direct deletes"
  ON chat_messages FOR DELETE
  TO authenticated
  USING (false);

-- RLS Policies for chat_blocked_terms
CREATE POLICY "Anyone can view blocked terms"
  ON chat_blocked_terms FOR SELECT
  TO authenticated
  USING (true);

-- Helper function: Check rate limit
CREATE OR REPLACE FUNCTION check_chat_rate_limit(p_user_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_last_message_at timestamptz;
BEGIN
  -- Get timestamp of user's last message
  SELECT created_at INTO v_last_message_at
  FROM chat_messages
  WHERE user_id = p_user_id
  ORDER BY created_at DESC
  LIMIT 1;
  
  -- If no previous message, allow
  IF v_last_message_at IS NULL THEN
    RETURN true;
  END IF;
  
  -- Check if 3 seconds have passed
  RETURN (now() - v_last_message_at) >= interval '3 seconds';
END;
$$;

-- Helper function: Check for blocked terms
CREATE OR REPLACE FUNCTION contains_blocked_terms(p_message text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_term text;
BEGIN
  FOR v_term IN SELECT term FROM chat_blocked_terms LOOP
    IF lower(p_message) LIKE '%' || lower(v_term) || '%' THEN
      RETURN true;
    END IF;
  END LOOP;
  
  RETURN false;
END;
$$;