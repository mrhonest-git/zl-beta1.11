/*
  # Create Quest and PvP RPC Functions
  
  1. Helper Functions
    - `calculate_level_up(current_xp, current_level)` - Calculate level progression
  
  2. Action Functions
    - `action_quest(player_uuid)` - Complete random quest
    - `action_pvp_attack(player_uuid, target_uuid)` - PvP combat
  
  3. Logic
    - Quest: Weighted random selection, XP/gold rewards, level up handling
    - PvP: Deterministic combat with seed, resource stealing, battle logging
*/

-- ============================================================================
-- HELPER: Calculate Level Up
-- ============================================================================
CREATE OR REPLACE FUNCTION calculate_level_up(current_xp INTEGER, current_level INTEGER)
RETURNS JSON AS $$
DECLARE
  v_level INTEGER := current_level;
  v_remaining_xp INTEGER := current_xp;
  v_xp_needed INTEGER;
BEGIN
  LOOP
    v_xp_needed := FLOOR(100 * POWER(v_level, 1.5));
    
    IF v_remaining_xp >= v_xp_needed THEN
      v_remaining_xp := v_remaining_xp - v_xp_needed;
      v_level := v_level + 1;
    ELSE
      EXIT;
    END IF;
  END LOOP;
  
  RETURN json_build_object(
    'level', v_level,
    'xp', v_remaining_xp
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- HELPER: Seeded Random (for deterministic PvP)
-- ============================================================================
CREATE OR REPLACE FUNCTION seeded_random(seed_text TEXT)
RETURNS NUMERIC AS $$
DECLARE
  v_hash BIGINT;
  v_result NUMERIC;
BEGIN
  v_hash := ('x' || substring(md5(seed_text) from 1 for 16))::bit(64)::bigint;
  v_result := abs(sin(v_hash::NUMERIC)) * 10000;
  RETURN v_result - floor(v_result);
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- ACTION: QUEST
-- ============================================================================
CREATE OR REPLACE FUNCTION action_quest(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_quest quests;
  v_total_weight INTEGER;
  v_random_value NUMERIC;
  v_is_success BOOLEAN;
  v_xp_gained INTEGER := 0;
  v_gold_gained INTEGER := 0;
  v_result_text TEXT;
  v_level_up_result JSON;
  v_new_level INTEGER;
  v_new_xp INTEGER;
  v_levels_gained INTEGER;
  v_log_id UUID;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 2 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 2 turns.');
  END IF;
  
  -- Get available quests
  SELECT SUM(weight) INTO v_total_weight
  FROM quests
  WHERE min_level <= v_player.level;
  
  IF v_total_weight IS NULL OR v_total_weight = 0 THEN
    RETURN json_build_object('error', 'No available quests');
  END IF;
  
  -- Weighted random selection
  v_random_value := random() * v_total_weight;
  
  SELECT * INTO v_quest
  FROM (
    SELECT *, SUM(weight) OVER (ORDER BY id) as cumulative_weight
    FROM quests
    WHERE min_level <= v_player.level
  ) q
  WHERE cumulative_weight >= v_random_value
  ORDER BY cumulative_weight
  LIMIT 1;
  
  -- Determine success (70% chance)
  v_is_success := random() < 0.7;
  
  IF v_is_success THEN
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_gold_gained := FLOOR(v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min)));
    v_result_text := format('%s\n\n%s\n\n%s\n\nRewards: %s XP, %s Gold', 
      v_quest.name, v_quest.description, v_quest.success_text, v_xp_gained, v_gold_gained);
  ELSE
    v_result_text := format('%s\n\n%s\n\n%s', 
      v_quest.name, v_quest.description, v_quest.failure_text);
  END IF;
  
  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;
  
  IF v_levels_gained > 0 THEN
    v_result_text := v_result_text || format('\n\nLevel Up! You are now level %s!', v_new_level);
  END IF;
  
  -- Update player
  UPDATE players
  SET 
    xp = v_new_xp,
    level = v_new_level,
    gold = gold + v_gold_gained,
    max_health = CASE WHEN v_levels_gained > 0 THEN max_health + (v_levels_gained * 10) ELSE max_health END,
    health = CASE WHEN v_levels_gained > 0 THEN LEAST(health + (v_levels_gained * 10), max_health + (v_levels_gained * 10)) ELSE health END,
    attack = CASE WHEN v_levels_gained > 0 THEN attack + v_levels_gained ELSE attack END,
    defense = CASE WHEN v_levels_gained > 0 THEN defense + v_levels_gained ELSE defense END,
    turns = turns - 2,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'quest',
    v_result_text,
    json_build_object('xp', v_xp_gained, 'gold', v_gold_gained, 'levelsGained', v_levels_gained)::jsonb,
    json_build_object('turns', 2)::jsonb,
    v_is_success
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'quest', json_build_object(
      'name', v_quest.name,
      'success', v_is_success,
      'xp', v_xp_gained,
      'gold', v_gold_gained,
      'levelUp', v_levels_gained > 0,
      'newLevel', v_new_level
    )
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- ACTION: PVP ATTACK
-- ============================================================================
CREATE OR REPLACE FUNCTION action_pvp_attack(player_uuid UUID, target_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_target players;
  v_battle_seed TEXT;
  v_attacker_power INTEGER;
  v_defender_power INTEGER;
  v_is_victory BOOLEAN;
  v_winner_id UUID;
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_log_id UUID;
  v_battle_log_id UUID;
BEGIN
  -- Check self-attack
  IF player_uuid = target_uuid THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 3 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 3 turns.');
  END IF;
  
  -- Get target
  SELECT * INTO v_target FROM players WHERE id = target_uuid;
  
  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;
  
  -- Generate battle seed
  v_battle_seed := player_uuid::TEXT || '-' || target_uuid::TEXT || '-' || extract(epoch from now())::TEXT;
  
  -- Calculate combat power
  v_attacker_power := v_player.attack + v_player.level + FLOOR(seeded_random(v_battle_seed) * 10);
  v_defender_power := v_target.defense + v_target.level + FLOOR(seeded_random(v_battle_seed || 'def') * 10);
  
  -- Determine victor
  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN player_uuid ELSE target_uuid END;
  
  IF v_is_victory THEN
    -- Calculate loot
    v_gold_stolen := FLOOR(v_target.gold * 0.1);
    v_food_stolen := FLOOR(v_target.food * 0.05);
    v_wood_stolen := FLOOR(v_target.wood * 0.05);
    v_stone_stolen := FLOOR(v_target.stone * 0.05);
    
    v_battle_text := format(
      '%s launched a surprise attack on %s! With %s attack power against %s defense, %s emerged victorious! Plundered: %s gold, %s food, %s wood, %s stone.',
      v_player.username, v_target.username, v_attacker_power, v_defender_power, v_player.username,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen
    );
    
    -- Update attacker (winner)
    UPDATE players
    SET 
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      turns = turns - 3,
      updated_at = NOW()
    WHERE id = player_uuid;
    
    -- Update defender (loser)
    UPDATE players
    SET 
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen)
    WHERE id = target_uuid;
  ELSE
    v_battle_text := format(
      '%s attacked %s, but %s''s defenses held strong! With only %s attack power against %s defense, the assault was repelled. %s retreated empty-handed.',
      v_player.username, v_target.username, v_target.username, v_attacker_power, v_defender_power, v_player.username
    );
    
    -- Update attacker (only lose turns)
    UPDATE players
    SET 
      turns = turns - 3,
      updated_at = NOW()
    WHERE id = player_uuid;
  END IF;
  
  -- Log to battle_logs
  INSERT INTO battle_logs (
    attacker_id, defender_id, attacker_username, defender_username,
    winner_id, attacker_power, defender_power,
    gold_stolen, food_stolen, wood_stolen, stone_stolen,
    battle_seed, battle_text
  )
  VALUES (
    player_uuid, target_uuid, v_player.username, v_target.username,
    v_winner_id, v_attacker_power, v_defender_power,
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
    v_battle_seed, v_battle_text
  )
  RETURNING id INTO v_battle_log_id;
  
  -- Create result text
  v_result_text := v_battle_text;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'pvp_attack',
    v_result_text,
    json_build_object('gold', v_gold_stolen, 'food', v_food_stolen, 'wood', v_wood_stolen, 'stone', v_stone_stolen)::jsonb,
    json_build_object('turns', 3)::jsonb,
    v_is_victory
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'battle', json_build_object(
      'victory', v_is_victory,
      'attackerPower', v_attacker_power,
      'defenderPower', v_defender_power,
      'battleLogId', v_battle_log_id,
      'spoils', json_build_object(
        'gold', v_gold_stolen,
        'food', v_food_stolen,
        'wood', v_wood_stolen,
        'stone', v_stone_stolen
      )
    )
  );
END;
$$ LANGUAGE plpgsql;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION calculate_level_up(INTEGER, INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION seeded_random(TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION action_quest(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION action_pvp_attack(UUID, UUID) TO authenticated;
