/*
  # Scale Training Cost with Stat Values

  1. Changes
    - Modify action_train function to make training more expensive as stats increase
    - Old formula: 25 + (5 * level)
    - New formula: 25 + (5 * level) + (2 * current_stat_value)
    - Example: Training attack at 10 attack = 25 + level_cost + 20 gold
    - Example: Training attack at 50 attack = 25 + level_cost + 100 gold
    - This creates diminishing returns and makes stat progression more strategic

  2. Security
    - No security changes
*/

CREATE OR REPLACE FUNCTION action_train(p_player_id uuid, p_stat_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_gold_cost integer;
  v_current_stat integer;
  v_result_text text;
  v_log_id uuid;
  v_upkeep_msg text;
BEGIN
  -- Validate stat type
  IF p_stat_type NOT IN ('attack', 'defense') THEN
    RAISE EXCEPTION 'Invalid stat type: %', p_stat_type;
  END IF;

  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  -- Get current stat value
  v_current_stat := CASE 
    WHEN p_stat_type = 'attack' THEN v_player.attack
    WHEN p_stat_type = 'defense' THEN v_player.defense
  END;

  -- Calculate cost: base + level scaling + stat scaling
  v_gold_cost := 25 + (5 * v_player.level) + (2 * v_current_stat);

  -- Validate resources
  IF v_player.turns < 3 THEN
    RAISE EXCEPTION 'Insufficient turns (need 3, have %)', v_player.turns;
  END IF;
  IF v_player.gold < v_gold_cost THEN
    RAISE EXCEPTION 'Insufficient gold (need %, have %)', v_gold_cost, v_player.gold;
  END IF;
  IF v_player.food < 1 THEN
    RAISE EXCEPTION 'Insufficient food (need 1, have %)', v_player.food;
  END IF;

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 3,
    gold = gold - v_gold_cost,
    food = food - 1,
    attack = CASE WHEN p_stat_type = 'attack' THEN attack + 1 ELSE attack END,
    defense = CASE WHEN p_stat_type = 'defense' THEN defense + 1 ELSE defense END
  WHERE id = p_player_id;

  v_result_text := format(
    'You trained intensively and increased your %s by 1!%s%s: %s → %s%sCost: %s gold, 1 food, 3 turns',
    p_stat_type,
    E'\n\n',
    p_stat_type,
    v_current_stat,
    v_current_stat + 1,
    E'\n\n',
    v_gold_cost
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    gold_delta, food_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'train', 3,
    -v_gold_cost, -1,
    v_result_text, format('Trained %s (cost scaled by stat value)', p_stat_type), true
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

GRANT EXECUTE ON FUNCTION action_train(uuid, text) TO authenticated;
