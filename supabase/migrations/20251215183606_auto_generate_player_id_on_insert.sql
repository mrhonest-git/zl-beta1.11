/*
  # Auto-Generate Player ID on Insert
  
  Adds a trigger to automatically generate player_id when a new player is created.
  This ensures that signup works correctly without manually specifying player_id.
  
  1. Changes
    - Create trigger function to auto-generate player_id
    - Add BEFORE INSERT trigger on players table
  
  2. Security
    - Maintains existing RLS policies
    - Only affects new player creation
*/

-- Create trigger function to auto-generate player_id
CREATE OR REPLACE FUNCTION trigger_generate_player_id()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.player_id IS NULL OR NEW.player_id = '' THEN
    NEW.player_id := generate_player_id();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop trigger if it exists
DROP TRIGGER IF EXISTS auto_generate_player_id ON players;

-- Create trigger to auto-generate player_id on insert
CREATE TRIGGER auto_generate_player_id
  BEFORE INSERT ON players
  FOR EACH ROW
  EXECUTE FUNCTION trigger_generate_player_id();