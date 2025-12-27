/*
  # Simplify Player ID to Sequential Numbers

  1. Changes
    - Remove "zl-" prefix and zero-padding from player_id
    - Change player_id to simple sequential numbers: 1, 2, 3, etc.
    - Update existing players to use new format
    - Update generate_player_id() function to return simple numbers

  2. Security
    - Maintains existing RLS policies
    - Player IDs remain unique and immutable
*/

-- Update the generate_player_id function to return simple numbers
CREATE OR REPLACE FUNCTION generate_player_id()
RETURNS TEXT AS $$
DECLARE
  next_num INTEGER;
BEGIN
  next_num := nextval('player_number_seq');
  RETURN next_num::TEXT;
END;
$$ LANGUAGE plpgsql;

-- Update existing players to use simple numbers (remove zl- prefix and leading zeros)
UPDATE players
SET player_id = CAST(CAST(REPLACE(player_id, 'zl-', '') AS INTEGER) AS TEXT);

-- Reset the sequence to the correct position
DO $$
DECLARE
  v_max_id INTEGER;
BEGIN
  SELECT COALESCE(MAX(CAST(player_id AS INTEGER)), 0) INTO v_max_id FROM players;
  PERFORM setval('player_number_seq', v_max_id);
END $$;