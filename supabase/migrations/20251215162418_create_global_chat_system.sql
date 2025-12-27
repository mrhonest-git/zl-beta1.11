/*
  # Create Global Chat System

  1. New Tables
    - `global_chat`
      - `id` (bigint, primary key, auto-increment)
      - `player_id` (uuid, foreign key to players)
      - `message` (text, the chat message)
      - `created_at` (timestamptz, message timestamp)
  
  2. Security
    - Enable RLS on `global_chat` table
    - Add policy for authenticated users to read all global messages
    - Add policy for authenticated users to send global messages (their own)
  
  3. Indexes
    - Index on created_at for efficient message retrieval
    - Index on player_id for user lookups
*/

-- Create global_chat table
CREATE TABLE IF NOT EXISTS global_chat (
  id bigint PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  message text NOT NULL,
  created_at timestamptz DEFAULT now() NOT NULL
);

-- Enable RLS
ALTER TABLE global_chat ENABLE ROW LEVEL SECURITY;

-- Policy: Anyone authenticated can read all global messages
CREATE POLICY "Authenticated users can read all global messages"
  ON global_chat
  FOR SELECT
  TO authenticated
  USING (true);

-- Policy: Authenticated users can insert their own messages
CREATE POLICY "Authenticated users can send global messages"
  ON global_chat
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = player_id);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_global_chat_created_at ON global_chat(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_global_chat_player_id ON global_chat(player_id);