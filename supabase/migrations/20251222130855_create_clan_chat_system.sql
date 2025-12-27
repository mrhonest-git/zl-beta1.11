/*
  # Create Clan Chat System

  1. New Tables
    - `clan_chat` - Stores clan chat messages
      - `id` (bigint, primary key, auto-increment)
      - `clan_id` (uuid, references clans) - Clan that the message belongs to
      - `player_id` (uuid, references players) - Player who sent the message
      - `message` (text) - Message content
      - `created_at` (timestamptz) - Timestamp when message was sent

  2. Security
    - Enable RLS on `clan_chat` table
    - Only clan members can view their clan's messages
    - Only clan members can send messages to their clan

  3. Indexes
    - Index on clan_id for fast message retrieval
    - Index on created_at for ordering
*/

-- Create clan_chat table
CREATE TABLE IF NOT EXISTS clan_chat (
  id bigint PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  message text NOT NULL,
  created_at timestamptz DEFAULT now() NOT NULL
);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_clan_chat_clan_id ON clan_chat(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_chat_created_at ON clan_chat(created_at DESC);

-- Enable RLS
ALTER TABLE clan_chat ENABLE ROW LEVEL SECURITY;

-- Policy: Clan members can read their clan's messages
CREATE POLICY "Clan members can view clan chat"
  ON clan_chat FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = clan_chat.clan_id
      AND clan_members.player_id = auth.uid()
    )
  );

-- Policy: Clan members can send messages to their clan
CREATE POLICY "Clan members can send messages"
  ON clan_chat FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = clan_chat.clan_id
      AND clan_members.player_id = auth.uid()
    )
  );
