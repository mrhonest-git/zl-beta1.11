/*
  # Fix Turn Regeneration Column Reference

  1. Changes
    - Update apply_turn_and_hp_regen function to use correct column names
    - Use last_turn_at instead of last_turn_regen
    - Ensure last_health_regen column is properly initialized

  2. Notes
    - Fixes "column last_turn_regen does not exist" error
    - Maintains backward compatibility
*/

-- Update the turn and HP regeneration function with correct column names
CREATE OR REPLACE FUNCTION apply_turn_and_hp_regen(p_player_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_last_regen timestamptz;
  v_last_hp_regen timestamptz;
  v_current_turns integer;
  v_current_health integer;
  v_max_health integer;
  v_minutes_passed numeric;
  v_hp_minutes_passed numeric;
  v_turns_to_add integer;
  v_hp_to_add integer;
BEGIN
  SELECT last_turn_at, last_health_regen, turns, health, max_health
  INTO v_last_regen, v_last_hp_regen, v_current_turns, v_current_health, v_max_health
  FROM players
  WHERE id = p_player_id;

  -- Calculate turn regeneration (1 turn per 8 minutes, cap at 80)
  v_minutes_passed := EXTRACT(EPOCH FROM (now() - v_last_regen)) / 60;
  v_turns_to_add := LEAST(FLOOR(v_minutes_passed / 8), 80 - v_current_turns);

  -- Calculate HP regeneration (1 HP per 60 minutes)
  v_hp_minutes_passed := EXTRACT(EPOCH FROM (now() - COALESCE(v_last_hp_regen, v_last_regen))) / 60;
  v_hp_to_add := LEAST(FLOOR(v_hp_minutes_passed / 60), v_max_health - v_current_health);

  IF v_turns_to_add > 0 OR v_hp_to_add > 0 THEN
    UPDATE players
    SET 
      turns = turns + v_turns_to_add,
      health = LEAST(health + v_hp_to_add, max_health),
      last_turn_at = CASE 
        WHEN v_turns_to_add > 0 THEN now() 
        ELSE last_turn_at 
      END,
      last_health_regen = CASE 
        WHEN v_hp_to_add > 0 THEN now() 
        ELSE COALESCE(last_health_regen, now())
      END
    WHERE id = p_player_id;
  END IF;
END;
$$;

-- Ensure all players have last_health_regen initialized
UPDATE players
SET last_health_regen = COALESCE(last_health_regen, last_turn_at, now())
WHERE last_health_regen IS NULL;
