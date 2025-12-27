/*
  # Integrate Clan Bonuses into Game Actions

  ## Overview
  Update action functions to apply clan bonuses based on clan type:
    - WAR: +5% PvP gains, +5% PvP losses
    - DEFENSE: -8% losses taken
    - PROSPERITY: +5% gold income from Work/Quest

  ## Modified Functions
    - `action_work` - Apply PROSPERITY bonus
    - `action_quest` - Apply PROSPERITY bonus
    - `action_pvp_attack` - Apply WAR and DEFENSE bonuses, log to clan

  ## Notes
    - Bonuses only apply if bonuses_disabled_until is NULL or expired
    - Check upkeep before any action
    - Log PvP attacks/deaths to clan logs
*/

-- Drop existing functions
DROP FUNCTION IF EXISTS action_work(UUID);
DROP FUNCTION IF EXISTS action_quest(UUID);
DROP FUNCTION IF EXISTS action_pvp_attack(UUID, UUID);

-- Update action_work to include PROSPERITY bonus
CREATE OR REPLACE FUNCTION action_work(p_player_id UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_gold_gained INTEGER;
  v_result_text TEXT;
  v_log_id UUID;
  v_clan_type TEXT;
  v_bonuses_active BOOLEAN;
  v_clan_id UUID;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(p_player_id);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Get clan info and check upkeep
  SELECT cm.clan_id, c.clan_type, 
         (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
  INTO v_clan_id, v_clan_type, v_bonuses_active
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_player_id;
  
  -- Check and apply upkeep if in a clan
  IF v_clan_id IS NOT NULL THEN
    PERFORM check_clan_upkeep(v_clan_id);
    
    -- Re-check bonus status after upkeep
    SELECT (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
    INTO v_bonuses_active
    FROM clans c
    WHERE c.id = v_clan_id;
  END IF;
  
  -- Calculate reward
  v_gold_gained := FLOOR((10 + (v_player.level * 2)) * (0.8 + (random() * 0.4)));
  
  -- Apply PROSPERITY bonus (+5%)
  IF v_clan_type = 'PROSPERITY' AND v_bonuses_active THEN
    v_gold_gained := FLOOR(v_gold_gained * 1.05);
  END IF;
  
  -- Update player
  UPDATE players
  SET 
    gold = gold + v_gold_gained,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = p_player_id;
  
  -- Create result text
  v_result_text := format('You worked hard and earned %s gold.', v_gold_gained);
  
  IF v_clan_type = 'PROSPERITY' AND v_bonuses_active THEN
    v_result_text := v_result_text || ' [Clan Bonus: +5%]';
  END IF;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    p_player_id,
    'work',
    v_result_text,
    json_build_object('gold', v_gold_gained)::jsonb,
    json_build_object('turns', 1)::jsonb,
    true
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object('gold', v_gold_gained)
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Update action_quest to include PROSPERITY bonus
CREATE OR REPLACE FUNCTION action_quest(p_player_id UUID)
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
  v_clan_type TEXT;
  v_bonuses_active BOOLEAN;
  v_clan_id UUID;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(p_player_id);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 2 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 2 turns.');
  END IF;
  
  -- Get clan info and check upkeep
  SELECT cm.clan_id, c.clan_type, 
         (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
  INTO v_clan_id, v_clan_type, v_bonuses_active
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_player_id;
  
  -- Check and apply upkeep if in a clan
  IF v_clan_id IS NOT NULL THEN
    PERFORM check_clan_upkeep(v_clan_id);
    
    -- Re-check bonus status after upkeep
    SELECT (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
    INTO v_bonuses_active
    FROM clans c
    WHERE c.id = v_clan_id;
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
    
    -- Apply PROSPERITY bonus (+5%)
    IF v_clan_type = 'PROSPERITY' AND v_bonuses_active THEN
      v_gold_gained := FLOOR(v_gold_gained * 1.05);
    END IF;
    
    v_result_text := format('%s\n\n%s\n\n%s\n\nRewards: %s XP, %s Gold', 
      v_quest.name, v_quest.description, v_quest.success_text, v_xp_gained, v_gold_gained);
    
    IF v_clan_type = 'PROSPERITY' AND v_bonuses_active THEN
      v_result_text := v_result_text || ' [Clan Bonus: +5%]';
    END IF;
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
  WHERE id = p_player_id;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    p_player_id,
    'quest',
    v_result_text,
    json_build_object('xp', v_xp_gained, 'gold', v_gold_gained, 'levelsGained', v_levels_gained)::jsonb,
    json_build_object('turns', 2)::jsonb,
    v_is_success
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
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
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Update action_pvp_attack to include clan bonuses and clan logging
CREATE OR REPLACE FUNCTION action_pvp_attack(p_player_id UUID, p_target_id UUID)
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
  v_attacker_clan_type TEXT;
  v_attacker_bonuses_active BOOLEAN;
  v_attacker_clan_id uuid;
  v_defender_clan_type TEXT;
  v_defender_bonuses_active BOOLEAN;
  v_defender_clan_id UUID;
BEGIN
  -- Check self-attack
  IF p_player_id = p_target_id THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(p_player_id);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 3 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 3 turns.');
  END IF;
  
  -- Get target
  SELECT * INTO v_target FROM players WHERE id = p_target_id;
  
  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;
  
  -- Get attacker clan info and check upkeep
  SELECT cm.clan_id, c.clan_type, 
         (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
  INTO v_attacker_clan_id, v_attacker_clan_type, v_attacker_bonuses_active
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_player_id;
  
  -- Check and apply upkeep if in a clan
  IF v_attacker_clan_id IS NOT NULL THEN
    PERFORM check_clan_upkeep(v_attacker_clan_id);
    
    -- Re-check bonus status after upkeep
    SELECT (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
    INTO v_attacker_bonuses_active
    FROM clans c
    WHERE c.id = v_attacker_clan_id;
  END IF;
  
  -- Get defender clan info
  SELECT cm.clan_id, c.clan_type, 
         (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now())
  INTO v_defender_clan_id, v_defender_clan_type, v_defender_bonuses_active
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_target_id;
  
  -- Generate battle seed
  v_battle_seed := p_player_id::TEXT || '-' || p_target_id::TEXT || '-' || extract(epoch from now())::TEXT;
  
  -- Calculate combat power
  v_attacker_power := v_player.attack + v_player.level + FLOOR(seeded_random(v_battle_seed) * 10);
  v_defender_power := v_target.defense + v_target.level + FLOOR(seeded_random(v_battle_seed || 'def') * 10);
  
  -- Determine victor
  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN p_player_id ELSE p_target_id END;
  
  IF v_is_victory THEN
    -- Calculate base loot
    v_gold_stolen := FLOOR(v_target.gold * 0.1);
    v_food_stolen := FLOOR(v_target.food * 0.05);
    v_wood_stolen := FLOOR(v_target.wood * 0.05);
    v_stone_stolen := FLOOR(v_target.stone * 0.05);
    
    -- Apply WAR bonus (+5% gains)
    IF v_attacker_clan_type = 'WAR' AND v_attacker_bonuses_active THEN
      v_gold_stolen := FLOOR(v_gold_stolen * 1.05);
      v_food_stolen := FLOOR(v_food_stolen * 1.05);
      v_wood_stolen := FLOOR(v_wood_stolen * 1.05);
      v_stone_stolen := FLOOR(v_stone_stolen * 1.05);
    END IF;
    
    -- Apply DEFENSE bonus (-8% losses for defender)
    IF v_defender_clan_type = 'DEFENSE' AND v_defender_bonuses_active THEN
      v_gold_stolen := FLOOR(v_gold_stolen * 0.92);
      v_food_stolen := FLOOR(v_food_stolen * 0.92);
      v_wood_stolen := FLOOR(v_wood_stolen * 0.92);
      v_stone_stolen := FLOOR(v_stone_stolen * 0.92);
    END IF;
    
    v_battle_text := format(
      '%s launched a surprise attack on %s! With %s attack power against %s defense, %s emerged victorious! Plundered: %s gold, %s food, %s wood, %s stone.',
      v_player.username, v_target.username, v_attacker_power, v_defender_power, v_player.username,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen
    );
    
    -- Add clan bonus indicators
    IF v_attacker_clan_type = 'WAR' AND v_attacker_bonuses_active THEN
      v_battle_text := v_battle_text || ' [War Clan: +5% loot]';
    END IF;
    IF v_defender_clan_type = 'DEFENSE' AND v_defender_bonuses_active THEN
      v_battle_text := v_battle_text || ' [Defender''s Defense Clan: -8% losses]';
    END IF;
    
    -- Update attacker (winner)
    UPDATE players
    SET 
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      turns = turns - 3,
      updated_at = NOW()
    WHERE id = p_player_id;
    
    -- Update defender (loser)
    UPDATE players
    SET 
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen)
    WHERE id = p_target_id;
    
    -- Log to attacker's clan
    IF v_attacker_clan_id IS NOT NULL THEN
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (v_attacker_clan_id, 'pvp_victory', 
        format('%s defeated %s in combat and plundered resources', v_player.username, v_target.username));
    END IF;
    
    -- Log to defender's clan
    IF v_defender_clan_id IS NOT NULL THEN
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (v_defender_clan_id, 'pvp_defeat', 
        format('%s was attacked by %s and lost resources', v_target.username, v_player.username));
    END IF;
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
    WHERE id = p_player_id;
    
    -- Log to attacker's clan
    IF v_attacker_clan_id IS NOT NULL THEN
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (v_attacker_clan_id, 'pvp_defeat', 
        format('%s''s attack on %s was repelled', v_player.username, v_target.username));
    END IF;
    
    -- Log to defender's clan
    IF v_defender_clan_id IS NOT NULL THEN
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (v_defender_clan_id, 'pvp_defense', 
        format('%s successfully defended against an attack by %s', v_target.username, v_player.username));
    END IF;
  END IF;
  
  -- Log to battle_logs
  INSERT INTO battle_logs (
    attacker_id, defender_id, attacker_username, defender_username,
    winner_id, attacker_power, defender_power,
    gold_stolen, food_stolen, wood_stolen, stone_stolen,
    battle_seed, battle_text
  )
  VALUES (
    p_player_id, p_target_id, v_player.username, v_target.username,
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
    p_player_id,
    'pvp_attack',
    v_result_text,
    json_build_object('gold', v_gold_stolen, 'food', v_food_stolen, 'wood', v_wood_stolen, 'stone', v_stone_stolen)::jsonb,
    json_build_object('turns', 3)::jsonb,
    v_is_victory
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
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
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION action_work(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION action_quest(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION action_pvp_attack(UUID, UUID) TO authenticated;