/*
  # Game Economy Overhaul - Database Schema

  1. New Tables
    - `player_upgrades`
      - `player_id` (uuid, foreign key to auth.users)
      - `halls_level` (integer, default 0) - Wood upgrades for maxHealth
      - `walls_level` (integer, default 0) - Stone upgrades for PvP loss reduction
      - `created_at` (timestamptz)
      - `updated_at` (timestamptz)
  
  2. Changes to action_logs
    - Add `turns_spent` (integer) - tracks turn cost
    - Add `gold_delta` (integer) - gold change
    - Add `food_delta` (integer) - food change
    - Add `wood_delta` (integer) - wood change
    - Add `stone_delta` (integer) - stone change
    - Add `hp_delta` (integer) - health change
    - Add `details_text` (text) - additional details

  3. Security
    - Enable RLS on player_upgrades
    - Add policies for reading and server-side updates
    - Update action_logs policies
*/

-- Create player_upgrades table
CREATE TABLE IF NOT EXISTS player_upgrades (
  player_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  halls_level integer DEFAULT 0 NOT NULL CHECK (halls_level >= 0),
  walls_level integer DEFAULT 0 NOT NULL CHECK (walls_level >= 0),
  created_at timestamptz DEFAULT now() NOT NULL,
  updated_at timestamptz DEFAULT now() NOT NULL
);

ALTER TABLE player_upgrades ENABLE ROW LEVEL SECURITY;

-- Players can read their own upgrades and others' for visibility
CREATE POLICY "Users can read all upgrades"
  ON player_upgrades FOR SELECT
  TO authenticated
  USING (true);

-- Only server functions can update upgrades
CREATE POLICY "Only server can update upgrades"
  ON player_upgrades FOR ALL
  TO authenticated
  USING (false)
  WITH CHECK (false);

-- Add new columns to action_logs if they don't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'turns_spent'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN turns_spent integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'gold_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN gold_delta integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'food_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN food_delta integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'wood_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN wood_delta integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'stone_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN stone_delta integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'hp_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN hp_delta integer DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'action_logs' AND column_name = 'details_text'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN details_text text DEFAULT '';
  END IF;
END $$;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_action_logs_player_created 
  ON action_logs(player_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_action_logs_action_type 
  ON action_logs(action_type);

-- Function to initialize player upgrades
CREATE OR REPLACE FUNCTION initialize_player_upgrades(p_player_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO player_upgrades (player_id, halls_level, walls_level)
  VALUES (p_player_id, 0, 0)
  ON CONFLICT (player_id) DO NOTHING;
END;
$$;

-- Initialize upgrades for existing players
INSERT INTO player_upgrades (player_id, halls_level, walls_level)
SELECT id, 0, 0 
FROM auth.users
WHERE id NOT IN (SELECT player_id FROM player_upgrades)
ON CONFLICT (player_id) DO NOTHING;
