/*
  # Add Health Regeneration to All Actions

  1. Updates
    - action_work: Apply health regen before action
    - action_gather: Apply health regen before action
    - action_train: Apply health regen before action

  2. Purpose
    - Ensures health regenerates consistently across all actions
    - Players see health updates whenever they take any action
*/

-- ============================================================================
-- UPDATE ACTION: WORK (Add Health Regen)
-- ============================================================================
CREATE OR REPLACE FUNCTION action_work(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_gold_gained INTEGER;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Calculate reward
  v_gold_gained := FLOOR((10 + (v_player.level * 2)) * (0.8 + (random() * 0.4)));
  
  -- Update player
  UPDATE players
  SET 
    gold = gold + v_gold_gained,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  v_result_text := format('You worked hard and earned %s gold.', v_gold_gained);
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'work',
    v_result_text,
    json_build_object('gold', v_gold_gained)::jsonb,
    json_build_object('turns', 1)::jsonb,
    true
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object('gold', v_gold_gained)
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- UPDATE ACTION: GATHER (Add Health Regen)
-- ============================================================================
CREATE OR REPLACE FUNCTION action_gather(player_uuid UUID, resource_type TEXT)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_amount_gained INTEGER;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Validate resource type
  IF resource_type NOT IN ('food', 'wood', 'stone') THEN
    RETURN json_build_object('error', 'Invalid resource type');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Calculate amount
  v_amount_gained := FLOOR((8 + (v_player.level * 1.5)) * (0.8 + (random() * 0.4)));
  
  -- Update player
  UPDATE players
  SET 
    food = CASE WHEN resource_type = 'food' THEN food + v_amount_gained ELSE food END,
    wood = CASE WHEN resource_type = 'wood' THEN wood + v_amount_gained ELSE wood END,
    stone = CASE WHEN resource_type = 'stone' THEN stone + v_amount_gained ELSE stone END,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  v_result_text := format('You gathered %s %s.', v_amount_gained, resource_type);
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'gather',
    v_result_text,
    json_build_object(resource_type, v_amount_gained)::jsonb,
    json_build_object('turns', 1)::jsonb,
    true
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object(resource_type, v_amount_gained)
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- UPDATE ACTION: TRAIN (Add Health Regen)
-- ============================================================================
CREATE OR REPLACE FUNCTION action_train(player_uuid UUID, stat_type TEXT)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_current_stat INTEGER;
  v_food_cost INTEGER;
  v_stat_gain INTEGER;
  v_gain_chance NUMERIC;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Validate stat type
  IF stat_type NOT IN ('attack', 'defense') THEN
    RETURN json_build_object('error', 'Invalid stat type');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  -- Check turns
  IF v_player.turns < 3 THEN
    RETURN json_build_object('error', 'Not enough turns. Training requires 3 turns.');
  END IF;
  
  -- Get current stat
  v_current_stat := CASE WHEN stat_type = 'attack' THEN v_player.attack ELSE v_player.defense END;
  
  -- Calculate food cost
  v_food_cost := FLOOR(5 * (1 + (v_current_stat::NUMERIC / 50)));
  
  -- Check food
  IF v_player.food < v_food_cost THEN
    RETURN json_build_object('error', format('Not enough food. Need %s food.', v_food_cost));
  END IF;
  
  -- Calculate gain chance and stat gain
  v_gain_chance := GREATEST(0.5, 1 - (v_current_stat::NUMERIC / 100));
  v_stat_gain := CASE WHEN random() < v_gain_chance THEN 1 ELSE 0 END;
  
  -- Update player
  UPDATE players
  SET 
    attack = CASE WHEN stat_type = 'attack' THEN attack + v_stat_gain ELSE attack END,
    defense = CASE WHEN stat_type = 'defense' THEN defense + v_stat_gain ELSE defense END,
    food = food - v_food_cost,
    turns = turns - 3,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  IF v_stat_gain > 0 THEN
    v_result_text := format('Training successful! Your %s increased by %s.', stat_type, v_stat_gain);
  ELSE
    v_result_text := 'You trained hard but didn''t improve this time. Keep trying!';
  END IF;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'train',
    v_result_text,
    json_build_object(stat_type, v_stat_gain)::jsonb,
    json_build_object('turns', 3, 'food', v_food_cost)::jsonb,
    v_stat_gain > 0
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object(stat_type, v_stat_gain, 'foodCost', v_food_cost)
  );
END;
$$ LANGUAGE plpgsql;
