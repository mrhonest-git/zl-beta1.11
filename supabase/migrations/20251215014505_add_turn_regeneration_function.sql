/*
  # Add Turn Regeneration PostgreSQL Function
  
  1. New Function
    - `apply_turn_regen(player_uuid)` - Server-side turn regeneration
      - Calculates elapsed minutes since last_turn_at
      - Adds floor(elapsed_minutes / 5) turns (capped at 100)
      - Updates last_turn_at to account for regenerated turns
      - Returns the updated player row
  
  2. Benefits
    - Eliminates client-side or edge function time calculations
    - Ensures consistent turn regeneration logic
    - Atomic operation prevents race conditions
    - Easier to test and debug
  
  3. Logic
    - Get current time and last_turn_at
    - Calculate elapsed minutes
    - Determine how many full 5-minute intervals passed
    - Add turns (capped at 100)
    - Update last_turn_at by the exact intervals regenerated
    - Return updated player state
  
  4. Usage
    - Call before every action to ensure player has latest turn count
    - Can be called independently to check/update turn status
*/

-- Create the turn regeneration function
CREATE OR REPLACE FUNCTION apply_turn_regen(player_uuid UUID)
RETURNS players AS $$
DECLARE
  player_record players;
  elapsed_minutes NUMERIC;
  turns_to_add INTEGER;
  intervals_passed INTEGER;
  new_turns INTEGER;
  new_last_turn_at TIMESTAMPTZ;
BEGIN
  -- Lock the player row for update to prevent race conditions
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  -- If player not found, return null
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  -- Calculate elapsed time in minutes
  elapsed_minutes := EXTRACT(EPOCH FROM (NOW() - player_record.last_turn_at)) / 60;
  
  -- Calculate how many 5-minute intervals have passed
  intervals_passed := FLOOR(elapsed_minutes / 5)::INTEGER;
  
  -- If no full intervals passed, return player as-is
  IF intervals_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate turns to add (capped at bringing total to 100)
  turns_to_add := LEAST(intervals_passed, 100 - player_record.turns);
  
  -- If no turns to add (already at cap), return as-is
  IF turns_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate new turn count (capped at 100)
  new_turns := LEAST(player_record.turns + turns_to_add, 100);
  
  -- Calculate new last_turn_at (advance by the number of turns actually added)
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '5 minutes');
  
  -- Update the player record
  UPDATE players
  SET 
    turns = new_turns,
    last_turn_at = new_last_turn_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Return updated player record
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$ LANGUAGE plpgsql;

-- Create a debug/test function to check turn regeneration without updating
CREATE OR REPLACE FUNCTION check_turn_regen(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  player_record players;
  elapsed_minutes NUMERIC;
  intervals_passed INTEGER;
  turns_to_add INTEGER;
  new_turns INTEGER;
  new_last_turn_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  IF NOT FOUND THEN
    RETURN json_build_object(
      'error', 'Player not found'
    );
  END IF;
  
  elapsed_minutes := EXTRACT(EPOCH FROM (NOW() - player_record.last_turn_at)) / 60;
  intervals_passed := FLOOR(elapsed_minutes / 5)::INTEGER;
  turns_to_add := LEAST(intervals_passed, 100 - player_record.turns);
  new_turns := LEAST(player_record.turns + turns_to_add, 100);
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '5 minutes');
  
  RETURN json_build_object(
    'current_turns', player_record.turns,
    'elapsed_minutes', elapsed_minutes,
    'intervals_passed', intervals_passed,
    'turns_to_add', turns_to_add,
    'new_turns', new_turns,
    'current_last_turn_at', player_record.last_turn_at,
    'new_last_turn_at', new_last_turn_at,
    'time_until_next_turn', CASE 
      WHEN new_turns >= 100 THEN 'At maximum'
      ELSE (5 - (elapsed_minutes::NUMERIC % 5))::TEXT || ' minutes'
    END
  );
END;
$$ LANGUAGE plpgsql;

-- Grant execute permissions to authenticated users
GRANT EXECUTE ON FUNCTION apply_turn_regen(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION check_turn_regen(UUID) TO authenticated;
