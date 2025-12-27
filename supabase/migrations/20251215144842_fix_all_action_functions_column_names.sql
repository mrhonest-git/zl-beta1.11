/*
  # Fix all action functions to use correct column names

  1. Changes
    - Recreate action_work to use gold_delta instead of gold_change
    - Recreate action_gather to use food_delta, wood_delta, stone_delta instead of _change variants
  
  2. Notes
    - Ensures all action log inserts use consistent column naming: *_delta not *_change
*/

-- Fix action_work
DROP FUNCTION IF EXISTS action_work(uuid);

CREATE FUNCTION action_work(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_gold_earned integer;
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

  -- Validate turns
  IF v_player.turns < 1 THEN
    RAISE EXCEPTION 'Insufficient turns (need 1, have %)', v_player.turns;
  END IF;

  -- Calculate gold earned (base 5-15 + level)
  v_gold_earned := FLOOR(5 + RANDOM() * 10 + v_player.level);

  -- Deduct turn, add gold
  UPDATE players
  SET 
    turns = turns - 1,
    gold = gold + v_gold_earned
  WHERE id = p_player_id;

  v_result_text := format('You worked hard and earned %s gold!', v_gold_earned);

  -- Log action (using correct column name: gold_delta)
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    gold_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'work', 1,
    v_gold_earned,
    v_result_text, 'Worked for gold', true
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

-- Fix action_gather
DROP FUNCTION IF EXISTS action_gather(uuid, text);

CREATE FUNCTION action_gather(p_player_id uuid, p_resource_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_amount_gathered integer;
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

  -- Validate resource type
  IF p_resource_type NOT IN ('food', 'wood', 'stone') THEN
    RAISE EXCEPTION 'Invalid resource type. Must be food, wood, or stone.';
  END IF;

  -- Validate turns
  IF v_player.turns < 1 THEN
    RAISE EXCEPTION 'Insufficient turns (need 1, have %)', v_player.turns;
  END IF;

  -- Calculate amount gathered (8-15 + level bonus)
  v_amount_gathered := FLOOR(8 + RANDOM() * 7 + v_player.level * 0.5);

  -- Deduct turn, add resource
  UPDATE players
  SET 
    turns = turns - 1,
    food = CASE WHEN p_resource_type = 'food' THEN food + v_amount_gathered ELSE food END,
    wood = CASE WHEN p_resource_type = 'wood' THEN wood + v_amount_gathered ELSE wood END,
    stone = CASE WHEN p_resource_type = 'stone' THEN stone + v_amount_gathered ELSE stone END
  WHERE id = p_player_id;

  v_result_text := format('You gathered %s %s!', v_amount_gathered, p_resource_type);

  -- Log action (using correct column names: food_delta, wood_delta, stone_delta)
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    food_delta, wood_delta, stone_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'gather', 1,
    CASE WHEN p_resource_type = 'food' THEN v_amount_gathered ELSE 0 END,
    CASE WHEN p_resource_type = 'wood' THEN v_amount_gathered ELSE 0 END,
    CASE WHEN p_resource_type = 'stone' THEN v_amount_gathered ELSE 0 END,
    v_result_text, format('Gathered %s', p_resource_type), true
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

GRANT EXECUTE ON FUNCTION action_work(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION action_gather(uuid, text) TO authenticated;
