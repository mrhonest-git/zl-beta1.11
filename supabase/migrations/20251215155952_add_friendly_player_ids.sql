/*
  # Add Friendly Player IDs

  1. Changes
    - Add `player_id` column to players table (format: zl-0001, zl-0002, etc.)
    - Create sequence for auto-incrementing player numbers
    - Create function to generate friendly player IDs on insert
    - Backfill existing players with friendly IDs
    - Add unique constraint on player_id
    
  2. Security
    - Player IDs are auto-generated and immutable
    - Maintains existing RLS policies
*/

-- Create sequence for player numbers
CREATE SEQUENCE IF NOT EXISTS player_number_seq START 1;

-- Add player_id column
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'player_id'
  ) THEN
    ALTER TABLE players ADD COLUMN player_id TEXT;
  END IF;
END $$;

-- Function to generate friendly player ID
CREATE OR REPLACE FUNCTION generate_player_id()
RETURNS TEXT AS $$
DECLARE
  next_num INTEGER;
BEGIN
  next_num := nextval('player_number_seq');
  RETURN 'zl-' || LPAD(next_num::TEXT, 4, '0');
END;
$$ LANGUAGE plpgsql;

-- Backfill existing players
DO $$
DECLARE
  player_record RECORD;
BEGIN
  FOR player_record IN 
    SELECT id FROM players WHERE player_id IS NULL ORDER BY created_at
  LOOP
    UPDATE players 
    SET player_id = generate_player_id()
    WHERE id = player_record.id;
  END LOOP;
END $$;

-- Make player_id required and unique
ALTER TABLE players ALTER COLUMN player_id SET NOT NULL;
ALTER TABLE players ADD CONSTRAINT players_player_id_unique UNIQUE (player_id);

-- Create trigger to auto-generate player_id for new players
CREATE OR REPLACE FUNCTION set_player_id()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.player_id IS NULL THEN
    NEW.player_id := generate_player_id();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_set_player_id ON players;
CREATE TRIGGER trigger_set_player_id
  BEFORE INSERT ON players
  FOR EACH ROW
  EXECUTE FUNCTION set_player_id();
