/*
  # Update Turn Economy System

  1. Changes
    - Turn regeneration interval: 5 minutes → 12 minutes
    - Turn cap: 100 → 80
    - Multi-turn actions introduced (handled in RPC functions)

  2. Updated Functions
    - `apply_turn_regen(player_uuid)` - Now regenerates 1 turn every 12 minutes, capped at 80
    - `check_turn_regen(player_uuid)` - Updated debug function with new timing

  3. Security
    - Server-authoritative turn management
    - Atomic operations prevent race conditions
*/

-- Update the turn regeneration function with new economy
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
  
  -- Calculate how many 12-minute intervals have passed
  intervals_passed := FLOOR(elapsed_minutes / 12)::INTEGER;
  
  -- If no full intervals passed, return player as-is
  IF intervals_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate turns to add (capped at bringing total to 80)
  turns_to_add := LEAST(intervals_passed, 80 - player_record.turns);
  
  -- If no turns to add (already at cap), return as-is
  IF turns_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate new turn count (capped at 80)
  new_turns := LEAST(player_record.turns + turns_to_add, 80);
  
  -- Calculate new last_turn_at (advance by the number of turns actually added)
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '12 minutes');
  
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

-- Update the debug/test function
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
  intervals_passed := FLOOR(elapsed_minutes / 12)::INTEGER;
  turns_to_add := LEAST(intervals_passed, 80 - player_record.turns);
  new_turns := LEAST(player_record.turns + turns_to_add, 80);
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '12 minutes');
  
  RETURN json_build_object(
    'current_turns', player_record.turns,
    'elapsed_minutes', elapsed_minutes,
    'intervals_passed', intervals_passed,
    'turns_to_add', turns_to_add,
    'new_turns', new_turns,
    'current_last_turn_at', player_record.last_turn_at,
    'new_last_turn_at', new_last_turn_at,
    'time_until_next_turn', CASE 
      WHEN new_turns >= 80 THEN 'At maximum'
      ELSE (12 - (elapsed_minutes::NUMERIC % 12))::TEXT || ' minutes'
    END
  );
END;
$$ LANGUAGE plpgsql;
