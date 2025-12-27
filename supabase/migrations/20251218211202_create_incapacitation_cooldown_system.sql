/*
  # Create Incapacitation Cooldown System

  1. Changes
    - Add `incapacitated_until` timestamp to players table
    - When a player's health reaches 0 in PvP, they're incapacitated for 1 hour
    - Incapacitated players cannot be attacked
    - Incapacitation clears when:
      - The cooldown period expires (1 hour)
      - The player makes an attack (proves they've recovered)
    - All incapacitations are logged to world events

  2. New Columns
    - `incapacitated_until` (timestamptz, nullable)
      - NULL = not incapacitated
      - Future timestamp = incapacitated until that time

  3. Security
    - No RLS changes needed (column is part of existing players table)
*/

-- Add incapacitation tracking column
ALTER TABLE players 
ADD COLUMN IF NOT EXISTS incapacitated_until timestamptz DEFAULT NULL;

-- Create index for efficient querying
CREATE INDEX IF NOT EXISTS idx_players_incapacitated_until 
ON players(incapacitated_until) 
WHERE incapacitated_until IS NOT NULL;

-- Create helper function to check if player is incapacitated
CREATE OR REPLACE FUNCTION is_player_incapacitated(p_player_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_incapacitated_until timestamptz;
BEGIN
  SELECT incapacitated_until INTO v_incapacitated_until
  FROM players
  WHERE id = p_player_id;

  -- Player is incapacitated if timestamp is in the future
  RETURN v_incapacitated_until IS NOT NULL AND v_incapacitated_until > NOW();
END;
$$;

GRANT EXECUTE ON FUNCTION is_player_incapacitated(uuid) TO authenticated;

-- Create helper function to clear incapacitation
CREATE OR REPLACE FUNCTION clear_incapacitation(p_player_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE players
  SET incapacitated_until = NULL
  WHERE id = p_player_id
    AND incapacitated_until IS NOT NULL
    AND incapacitated_until > NOW();
END;
$$;

GRANT EXECUTE ON FUNCTION clear_incapacitation(uuid) TO authenticated;
