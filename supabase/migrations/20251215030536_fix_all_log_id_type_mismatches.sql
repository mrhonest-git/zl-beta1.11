/*
  # Fix All Log ID Type Mismatches

  1. Changes
    - Update sanctuary upgrade functions to use UUID for log_id
    - Update quest and PvP functions to use UUID for log_id
    - Fixes remaining "invalid input syntax for type bigint" errors

  2. Functions Updated
    - upgrade_halls
    - upgrade_walls
    - action_quest
    - action_pvp_attack
*/

-- Upgrade Halls (fix v_log_id type)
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
  v_log_id uuid;  -- Changed from bigint to uuid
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

-- Upgrade Walls (fix v_log_id type)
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
  v_log_id uuid;  -- Changed from bigint to uuid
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

-- Quest action (fix v_log_id type)
CREATE OR REPLACE FUNCTION action_quest(p_player_id uuid, p_difficulty text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_base_reward integer;
  v_success_chance numeric;
  v_roll numeric;
  v_success boolean;
  v_gold_reward integer := 0;
  v_xp_reward integer := 0;
  v_food_reward integer := 0;
  v_hp_damage integer := 0;
  v_result_text text;
  v_log_id uuid;  -- Changed from bigint to uuid
  v_upkeep_msg text;
  v_level_up boolean := false;
  v_god_bonus numeric := 1.0;
BEGIN
  -- Validate difficulty
  IF p_difficulty NOT IN ('easy', 'medium', 'hard') THEN
    RAISE EXCEPTION 'Invalid difficulty: %', p_difficulty;
  END IF;

  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  -- Validate resources
  IF v_player.turns < 5 THEN
    RAISE EXCEPTION 'Insufficient turns (need 5, have %)', v_player.turns;
  END IF;
  IF v_player.food < 3 THEN
    RAISE EXCEPTION 'Insufficient food (need 3, have %)', v_player.food;
  END IF;

  -- Calculate success chance based on difficulty and stats
  v_success_chance := CASE p_difficulty
    WHEN 'easy' THEN 0.75 + (v_player.attack + v_player.defense) * 0.005
    WHEN 'medium' THEN 0.55 + (v_player.attack + v_player.defense) * 0.004
    WHEN 'hard' THEN 0.35 + (v_player.attack + v_player.defense) * 0.003
  END;

  v_success_chance := LEAST(v_success_chance, 0.95);
  v_roll := RANDOM();
  v_success := v_roll <= v_success_chance;

  -- Calculate god bonus
  v_god_bonus := CASE v_player.faction
    WHEN 'Zeus' THEN 1.1
    WHEN 'Poseidon' THEN 1.0
    WHEN 'Hades' THEN 1.15
    ELSE 1.0
  END;

  IF v_success THEN
    -- Success rewards
    v_base_reward := CASE p_difficulty
      WHEN 'easy' THEN 20 + v_player.level * 3
      WHEN 'medium' THEN 40 + v_player.level * 5
      WHEN 'hard' THEN 70 + v_player.level * 8
    END;

    v_gold_reward := FLOOR(v_base_reward * (0.8 + RANDOM() * 0.4) * v_god_bonus);
    v_xp_reward := CASE p_difficulty
      WHEN 'easy' THEN 15 + FLOOR(RANDOM() * 11)
      WHEN 'medium' THEN 30 + FLOOR(RANDOM() * 16)
      WHEN 'hard' THEN 50 + FLOOR(RANDOM() * 21)
    END;
    v_food_reward := CASE p_difficulty
      WHEN 'easy' THEN 2 + FLOOR(RANDOM() * 3)
      WHEN 'medium' THEN 4 + FLOOR(RANDOM() * 5)
      WHEN 'hard' THEN 6 + FLOOR(RANDOM() * 7)
    END;

    -- Minor HP damage even on success
    v_hp_damage := CASE p_difficulty
      WHEN 'easy' THEN FLOOR(RANDOM() * 3)
      WHEN 'medium' THEN 2 + FLOOR(RANDOM() * 5)
      WHEN 'hard' THEN 5 + FLOOR(RANDOM() * 8)
    END;

    v_result_text := format(
      'Quest succeeded! You completed a %s quest.%sRewards: +%s gold, +%s XP, +%s food%sDamage taken: -%s HP',
      p_difficulty,
      E'\n\n',
      v_gold_reward,
      v_xp_reward,
      v_food_reward,
      E'\n',
      v_hp_damage
    );
  ELSE
    -- Failure penalties
    v_gold_reward := -FLOOR(10 + v_player.level * 2);
    v_xp_reward := FLOOR((CASE p_difficulty
      WHEN 'easy' THEN 5
      WHEN 'medium' THEN 10
      WHEN 'hard' THEN 15
    END) * 0.5);
    
    v_hp_damage := CASE p_difficulty
      WHEN 'easy' THEN 5 + FLOOR(RANDOM() * 6)
      WHEN 'medium' THEN 10 + FLOOR(RANDOM() * 11)
      WHEN 'hard' THEN 18 + FLOOR(RANDOM() * 13)
    END;

    v_result_text := format(
      'Quest failed! You were defeated in the %s quest.%sPenalty: %s gold, +%s XP (consolation)%sDamage taken: -%s HP',
      p_difficulty,
      E'\n\n',
      v_gold_reward,
      v_xp_reward,
      E'\n',
      v_hp_damage
    );
  END IF;

  -- Check for level up
  IF v_player.xp + v_xp_reward >= v_player.level * 100 THEN
    v_level_up := true;
    v_result_text := v_result_text || E'\n\n*** LEVEL UP! ***';
  END IF;

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 5,
    food = food - 3 + v_food_reward,
    gold = GREATEST(gold + v_gold_reward, 0),
    xp = xp + v_xp_reward,
    health = GREATEST(health - v_hp_damage, 1),
    level = CASE WHEN xp + v_xp_reward >= level * 100 THEN level + 1 ELSE level END,
    attack = CASE WHEN xp + v_xp_reward >= level * 100 THEN attack + 1 ELSE attack END,
    defense = CASE WHEN xp + v_xp_reward >= level * 100 THEN defense + 1 ELSE defense END
  WHERE id = p_player_id;

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'quest', 5,
    v_gold_reward, v_food_reward - 3, -v_hp_damage,
    v_result_text, format('%s quest attempt', p_difficulty), v_success
  ) RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  RETURN jsonb_build_object(
    'success', v_success,
    'levelUp', v_level_up,
    'player', row_to_json(v_player),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;

-- PvP attack (fix v_log_id type)
CREATE OR REPLACE FUNCTION action_pvp_attack(p_attacker_id uuid, p_defender_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_attacker record;
  v_defender record;
  v_attacker_power numeric;
  v_defender_power numeric;
  v_success boolean;
  v_gold_stolen integer := 0;
  v_resource_stolen integer := 0;
  v_resource_type text;
  v_loss_reduction numeric;
  v_attacker_damage integer;
  v_defender_damage integer;
  v_result_text text;
  v_log_id uuid;  -- Changed from bigint to uuid
  v_upkeep_msg text;
  v_food_delta integer := 0;
  v_wood_delta integer := 0;
  v_stone_delta integer := 0;
  v_random_roll integer;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_attacker_id);
  v_upkeep_msg := apply_daily_upkeep(p_attacker_id);

  -- Get player states
  SELECT * INTO v_attacker FROM players WHERE id = p_attacker_id FOR UPDATE;
  SELECT * INTO v_defender FROM players WHERE id = p_defender_id FOR UPDATE;

  -- Validate resources
  IF v_attacker.turns < 6 THEN
    RAISE EXCEPTION 'Insufficient turns (need 6, have %)', v_attacker.turns;
  END IF;
  IF v_attacker.food < 4 THEN
    RAISE EXCEPTION 'Insufficient food (need 4, have %)', v_attacker.food;
  END IF;
  IF v_defender.health <= 0 THEN
    RAISE EXCEPTION 'Target is defeated (0 HP)';
  END IF;

  -- Calculate combat power with god bonuses
  v_attacker_power := v_attacker.attack * (1 + RANDOM() * 0.3) * 
    CASE v_attacker.faction WHEN 'Hades' THEN 1.15 ELSE 1.0 END;
  v_defender_power := v_defender.defense * (1 + RANDOM() * 0.3) *
    CASE v_defender.faction WHEN 'Poseidon' THEN 1.1 ELSE 1.0 END;

  v_success := v_attacker_power > v_defender_power;

  -- Calculate damage
  v_attacker_damage := FLOOR(5 + v_defender.attack * 0.3 + RANDOM() * 8);
  v_defender_damage := FLOOR(8 + v_attacker.attack * 0.5 + RANDOM() * 12);

  IF v_success THEN
    -- Get defender's loss reduction from walls
    v_loss_reduction := get_loss_reduction(p_defender_id);

    -- Calculate loot: 8-15% of gold
    v_gold_stolen := FLOOR(v_defender.gold * (0.08 + RANDOM() * 0.07));
    v_gold_stolen := FLOOR(v_gold_stolen * (1 - v_loss_reduction));

    -- Steal 5-12% of one random resource (weighted toward food)
    v_random_roll := FLOOR(RANDOM() * 10);
    IF v_random_roll <= 4 THEN
      v_resource_type := 'food';
    ELSIF v_random_roll <= 7 THEN
      v_resource_type := 'wood';
    ELSE
      v_resource_type := 'stone';
    END IF;

    v_resource_stolen := CASE v_resource_type
      WHEN 'food' THEN FLOOR(v_defender.food * (0.05 + RANDOM() * 0.07))
      WHEN 'wood' THEN FLOOR(v_defender.wood * (0.05 + RANDOM() * 0.07))
      WHEN 'stone' THEN FLOOR(v_defender.stone * (0.05 + RANDOM() * 0.07))
    END;
    v_resource_stolen := FLOOR(v_resource_stolen * (1 - v_loss_reduction));

    -- Set deltas
    IF v_resource_type = 'food' THEN v_food_delta := v_resource_stolen;
    ELSIF v_resource_type = 'wood' THEN v_wood_delta := v_resource_stolen;
    ELSIF v_resource_type = 'stone' THEN v_stone_delta := v_resource_stolen;
    END IF;

    v_result_text := format(
      'VICTORY! You defeated %s in combat!%sPlunder: +%s gold, +%s %s%sDamage: You took %s damage, %s took %s damage%s',
      v_defender.username,
      E'\n\n',
      v_gold_stolen,
      v_resource_stolen,
      v_resource_type,
      E'\n\n',
      v_attacker_damage,
      v_defender.username,
      v_defender_damage,
      CASE WHEN v_loss_reduction > 0 THEN 
        format(E'\n\n%s'' walls reduced losses by %s%%', v_defender.username, FLOOR(v_loss_reduction * 100))
      ELSE '' END
    );

    -- Update attacker
    UPDATE players
    SET 
      turns = turns - 6,
      food = food - 4 + v_food_delta,
      wood = wood + v_wood_delta,
      stone = stone + v_stone_delta,
      gold = gold + v_gold_stolen,
      health = GREATEST(health - v_attacker_damage, 1)
    WHERE id = p_attacker_id;

    -- Update defender
    UPDATE players
    SET 
      food = GREATEST(food - v_food_delta, 0),
      wood = GREATEST(wood - v_wood_delta, 0),
      stone = GREATEST(stone - v_stone_delta, 0),
      gold = GREATEST(gold - v_gold_stolen, 0),
      health = GREATEST(health - v_defender_damage, 1)
    WHERE id = p_defender_id;

  ELSE
    -- Attacker loses
    v_result_text := format(
      'DEFEAT! %s defended successfully!%sYou gained nothing and took %s damage.%s%s took %s damage defending.',
      v_defender.username,
      E'\n\n',
      v_attacker_damage,
      E'\n\n',
      v_defender.username,
      v_defender_damage
    );

    -- Update attacker (only costs)
    UPDATE players
    SET 
      turns = turns - 6,
      food = food - 4,
      health = GREATEST(health - v_attacker_damage, 1)
    WHERE id = p_attacker_id;

    -- Update defender (damage only)
    UPDATE players
    SET 
      health = GREATEST(health - v_defender_damage, 1)
    WHERE id = p_defender_id;
  END IF;

  -- Log attacker action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_attacker_id, 'pvp_attack', 6,
    CASE WHEN v_success THEN v_gold_stolen ELSE 0 END,
    -4 + v_food_delta,
    v_wood_delta,
    v_stone_delta,
    -v_attacker_damage,
    v_result_text, 
    format('Attacked %s', v_defender.username),
    v_success
  ) RETURNING id INTO v_log_id;

  -- Log defender action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_defender_id, 'pvp_defend', 0,
    CASE WHEN v_success THEN -v_gold_stolen ELSE 0 END,
    CASE WHEN v_success THEN -v_food_delta ELSE 0 END,
    CASE WHEN v_success THEN -v_wood_delta ELSE 0 END,
    CASE WHEN v_success THEN -v_stone_delta ELSE 0 END,
    -v_defender_damage,
    format('%s by %s', CASE WHEN v_success THEN 'Defeated' ELSE 'Successfully defended against' END, v_attacker.username),
    format('Defended against %s', v_attacker.username),
    NOT v_success
  );

  -- Return result
  SELECT * INTO v_attacker FROM players WHERE id = p_attacker_id;
  
  RETURN jsonb_build_object(
    'success', v_success,
    'player', row_to_json(v_attacker),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;