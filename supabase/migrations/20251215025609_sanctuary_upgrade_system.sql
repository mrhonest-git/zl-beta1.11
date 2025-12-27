/*
  # Sanctuary Upgrade System

  1. Halls Upgrade (Wood-based)
    - Increases maxHealth by +5 per level
    - Cost: 4 turns, 20 * (level + 1) wood, 30 * (level + 1) gold

  2. Walls Upgrade (Stone-based)
    - Reduces PvP losses by +2% per level (cap 20% at level 10)
    - Cost: 4 turns, 15 * (level + 1) stone, 40 * (level + 1) gold

  3. Security
    - Server-authoritative upgrades
    - Full resource validation
    - Automatic max_health updates
*/

-- Upgrade Halls (Wood -> MaxHealth)
CREATE OR REPLACE FUNCTION upgrade_halls(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_upgrades record;
  v_current_level integer;
  v_wood_cost integer;
  v_gold_cost integer;
  v_new_max_health integer;
  v_result_text text;
  v_log_id bigint;
  v_upkeep_msg text;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player and upgrade state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id FOR UPDATE;

  IF v_upgrades IS NULL THEN
    PERFORM initialize_player_upgrades(p_player_id);
    SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id FOR UPDATE;
  END IF;

  v_current_level := v_upgrades.halls_level;

  -- Calculate costs
  v_wood_cost := 20 * (v_current_level + 1);
  v_gold_cost := 30 * (v_current_level + 1);

  -- Validate resources
  IF v_player.turns < 4 THEN
    RAISE EXCEPTION 'Insufficient turns (need 4, have %)', v_player.turns;
  END IF;
  IF v_player.wood < v_wood_cost THEN
    RAISE EXCEPTION 'Insufficient wood (need %, have %)', v_wood_cost, v_player.wood;
  END IF;
  IF v_player.gold < v_gold_cost THEN
    RAISE EXCEPTION 'Insufficient gold (need %, have %)', v_gold_cost, v_player.gold;
  END IF;

  -- Calculate new max health
  v_new_max_health := get_max_health(p_player_id) + 5;

  -- Apply upgrade
  UPDATE player_upgrades
  SET 
    halls_level = halls_level + 1,
    updated_at = now()
  WHERE player_id = p_player_id;

  UPDATE players
  SET 
    turns = turns - 4,
    wood = wood - v_wood_cost,
    gold = gold - v_gold_cost,
    max_health = v_new_max_health
  WHERE id = p_player_id;

  v_result_text := format(
    'Halls upgraded to level %s!%sYour sanctuary grows stronger. Max Health increased to %s (+5).%sCost: %s wood, %s gold, 4 turns',
    v_current_level + 1,
    E'\n\n',
    v_new_max_health,
    E'\n\n',
    v_wood_cost,
    v_gold_cost
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    wood_delta, gold_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'upgrade_halls', 4,
    -v_wood_cost, -v_gold_cost,
    v_result_text, 
    format('Upgraded Halls to level %s', v_current_level + 1),
    true
  ) RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'upgrades', row_to_json(v_upgrades),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;

-- Upgrade Walls (Stone -> PvP Loss Reduction)
CREATE OR REPLACE FUNCTION upgrade_walls(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_upgrades record;
  v_current_level integer;
  v_stone_cost integer;
  v_gold_cost integer;
  v_new_reduction integer;
  v_result_text text;
  v_log_id bigint;
  v_upkeep_msg text;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player and upgrade state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id FOR UPDATE;

  IF v_upgrades IS NULL THEN
    PERFORM initialize_player_upgrades(p_player_id);
    SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id FOR UPDATE;
  END IF;

  v_current_level := v_upgrades.walls_level;

  -- Cap at level 10 (20% reduction)
  IF v_current_level >= 10 THEN
    RAISE EXCEPTION 'Walls are at maximum level (10)';
  END IF;

  -- Calculate costs
  v_stone_cost := 15 * (v_current_level + 1);
  v_gold_cost := 40 * (v_current_level + 1);

  -- Validate resources
  IF v_player.turns < 4 THEN
    RAISE EXCEPTION 'Insufficient turns (need 4, have %)', v_player.turns;
  END IF;
  IF v_player.stone < v_stone_cost THEN
    RAISE EXCEPTION 'Insufficient stone (need %, have %)', v_stone_cost, v_player.stone;
  END IF;
  IF v_player.gold < v_gold_cost THEN
    RAISE EXCEPTION 'Insufficient gold (need %, have %)', v_gold_cost, v_player.gold;
  END IF;

  -- Calculate new reduction
  v_new_reduction := (v_current_level + 1) * 2;

  -- Apply upgrade
  UPDATE player_upgrades
  SET 
    walls_level = walls_level + 1,
    updated_at = now()
  WHERE player_id = p_player_id;

  UPDATE players
  SET 
    turns = turns - 4,
    stone = stone - v_stone_cost,
    gold = gold - v_gold_cost
  WHERE id = p_player_id;

  v_result_text := format(
    'Walls upgraded to level %s!%sYour defenses grow stronger. PvP loss reduction: %s%% (+2%%).%sCost: %s stone, %s gold, 4 turns',
    v_current_level + 1,
    E'\n\n',
    v_new_reduction,
    E'\n\n',
    v_stone_cost,
    v_gold_cost
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    stone_delta, gold_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'upgrade_walls', 4,
    -v_stone_cost, -v_gold_cost,
    v_result_text, 
    format('Upgraded Walls to level %s', v_current_level + 1),
    true
  ) RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'upgrades', row_to_json(v_upgrades),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;

-- Get player upgrades (for UI)
CREATE OR REPLACE FUNCTION get_player_upgrades(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_upgrades record;
BEGIN
  SELECT * INTO v_upgrades FROM player_upgrades WHERE player_id = p_player_id;
  
  IF v_upgrades IS NULL THEN
    RETURN jsonb_build_object(
      'halls_level', 0,
      'walls_level', 0
    );
  END IF;

  RETURN row_to_json(v_upgrades)::jsonb;
END;
$$;
