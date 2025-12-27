/*
  # Game Actions with New Economy (v2)

  1. Drop and recreate actions with new costs
    - action_work: 1 turn, earn gold
    - action_gather: 1 turn, gather chosen resource (rebalanced yields)
    - action_train: 3 turns, (25 + 5*level) gold, 1 food
    - action_heal: 2 turns, 6 food, restore 8-14 HP

  2. All actions
    - Call apply_turn_and_hp_regen first
    - Call apply_daily_upkeep first
    - Validate resources atomically
    - Log with full resource tracking
    - Return formatted result text
*/

-- Drop existing functions
DROP FUNCTION IF EXISTS action_work(uuid);
DROP FUNCTION IF EXISTS action_gather(uuid, text);
DROP FUNCTION IF EXISTS action_train(uuid, text);
DROP FUNCTION IF EXISTS action_heal(uuid);

-- Work action (1 turn -> gold)
CREATE FUNCTION action_work(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_gold_earned integer;
  v_result_text text;
  v_log_id bigint;
  v_upkeep_msg text;
  v_god_bonus numeric := 1.0;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  -- Validate turns
  IF v_player.turns < 1 THEN
    RAISE EXCEPTION 'Insufficient turns (need 1, have %)', v_player.turns;
  END IF;

  -- Calculate gold (5-15 base + level bonus + god modifier)
  v_god_bonus := CASE v_player.faction
    WHEN 'Zeus' THEN 1.15
    WHEN 'Poseidon' THEN 1.0
    WHEN 'Hades' THEN 1.0
    ELSE 1.0
  END;

  v_gold_earned := FLOOR((5 + FLOOR(RANDOM() * 11) + v_player.level * 2) * v_god_bonus);

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 1,
    gold = gold + v_gold_earned
  WHERE id = p_player_id;

  v_result_text := format(
    'You worked hard and earned %s gold.%s',
    v_gold_earned,
    CASE WHEN v_player.faction = 'Zeus' THEN E'\n\nZeus'' blessing grants bonus gold!' ELSE '' END
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, gold_delta, 
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'work', 1, v_gold_earned,
    v_result_text, 'Earned gold through labor', true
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

-- Gather action (1 turn -> resource)
CREATE FUNCTION action_gather(p_player_id uuid, p_resource_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_amount integer;
  v_result_text text;
  v_log_id bigint;
  v_upkeep_msg text;
  v_god_bonus numeric := 1.0;
  v_food_delta integer := 0;
  v_wood_delta integer := 0;
  v_stone_delta integer := 0;
BEGIN
  -- Validate resource type
  IF p_resource_type NOT IN ('food', 'wood', 'stone') THEN
    RAISE EXCEPTION 'Invalid resource type: %', p_resource_type;
  END IF;

  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  -- Validate turns
  IF v_player.turns < 1 THEN
    RAISE EXCEPTION 'Insufficient turns (need 1, have %)', v_player.turns;
  END IF;

  -- Calculate god bonus
  v_god_bonus := CASE v_player.faction
    WHEN 'Poseidon' THEN 1.15
    ELSE 1.0
  END;

  -- Calculate amount (food easiest, stone hardest)
  v_amount := CASE p_resource_type
    WHEN 'food' THEN FLOOR((8 + FLOOR(RANDOM() * 7)) * v_god_bonus)  -- 8-14
    WHEN 'wood' THEN FLOOR((5 + FLOOR(RANDOM() * 6)) * v_god_bonus)  -- 5-10
    WHEN 'stone' THEN FLOOR((3 + FLOOR(RANDOM() * 5)) * v_god_bonus)  -- 3-7
  END;

  -- Set deltas for logging
  IF p_resource_type = 'food' THEN v_food_delta := v_amount;
  ELSIF p_resource_type = 'wood' THEN v_wood_delta := v_amount;
  ELSIF p_resource_type = 'stone' THEN v_stone_delta := v_amount;
  END IF;

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 1,
    food = CASE WHEN p_resource_type = 'food' THEN food + v_amount ELSE food END,
    wood = CASE WHEN p_resource_type = 'wood' THEN wood + v_amount ELSE wood END,
    stone = CASE WHEN p_resource_type = 'stone' THEN stone + v_amount ELSE stone END
  WHERE id = p_player_id;

  v_result_text := format(
    'You gathered %s %s.%s',
    v_amount,
    p_resource_type,
    CASE WHEN v_player.faction = 'Poseidon' THEN E'\n\nPoseidon''s blessing grants bonus resources!' ELSE '' END
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    food_delta, wood_delta, stone_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'gather', 1,
    v_food_delta, v_wood_delta, v_stone_delta,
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

-- Train action (3 turns, gold + level, 1 food -> stat increase)
CREATE FUNCTION action_train(p_player_id uuid, p_stat_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_gold_cost integer;
  v_result_text text;
  v_log_id bigint;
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

  -- Calculate cost
  v_gold_cost := 25 + (5 * v_player.level);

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
    'You trained intensively and increased your %s by 1!%sCost: %s gold, 1 food, 3 turns',
    p_stat_type,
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
    v_result_text, format('Trained %s', p_stat_type), true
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

-- Heal action (2 turns, 6 food -> restore 8-14 HP)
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
  v_log_id bigint;
  v_upkeep_msg text;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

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

  -- Log action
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
