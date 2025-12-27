/*
  # Fix action_heal function column names

  1. Changes
    - Recreate action_heal function to use correct column names
    - Use food_delta instead of food_change
    - Use hp_delta instead of health_change
  
  2. Notes
    - Ensures all action functions use consistent column naming
*/

-- Drop and recreate action_heal with correct column names
DROP FUNCTION IF EXISTS action_heal(uuid);

CREATE FUNCTION action_heal(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_hp_restored integer;
  v_actual_heal integer;
  v_result_text text;
  v_log_id uuid;
  v_upkeep_msg text;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;

  -- Validate resources
  IF v_player.turns < 2 THEN
    RAISE EXCEPTION 'Insufficient turns (need 2, have %)', v_player.turns;
  END IF;
  IF v_player.food < 6 THEN
    RAISE EXCEPTION 'Insufficient food (need 6, have %)', v_player.food;
  END IF;
  IF v_player.health >= v_player.max_health THEN
    RAISE EXCEPTION 'Already at full health (%/%)', v_player.health, v_player.max_health;
  END IF;

  -- Calculate healing (8-14 HP)
  v_hp_restored := 8 + FLOOR(RANDOM() * 7);
  v_actual_heal := LEAST(v_hp_restored, v_player.max_health - v_player.health);

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 2,
    food = food - 6,
    health = LEAST(health + v_hp_restored, max_health)
  WHERE id = p_player_id;

  v_result_text := format(
    'You rest and eat a hearty meal, restoring %s HP.%sHealth: %s/%s',
    v_actual_heal,
    E'\n\n',
    LEAST(v_player.health + v_actual_heal, v_player.max_health),
    v_player.max_health
  );

  -- Log action (using correct column names: food_delta and hp_delta)
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    food_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'heal', 2,
    -6, v_actual_heal,
    v_result_text, format('Restored %s HP', v_actual_heal), true
  ) RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;

GRANT EXECUTE ON FUNCTION action_heal(uuid) TO authenticated;
