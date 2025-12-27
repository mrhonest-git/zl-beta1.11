/*
  # Add God/Faction Passive Effects

  1. New Function
    - `apply_god_modifiers()` - Returns god-specific stat modifiers
    - Centralized function for all faction bonuses

  2. God Bonuses
    - Zeus: +10% gold from Work/Quests, increased PvP variance
    - Athena: +15% defense, -25% resource losses on defeat
    - Ares: +20% attack, +10% resource losses on defeat
    - Hermes: +10 turn cap (90), +50% health regen

  3. Updated Functions
    - action_work: Apply Zeus gold bonus
    - action_quest: Apply Zeus gold bonus
    - action_pvp_attack: Apply all combat modifiers
    - apply_turn_regen: Apply Hermes turn cap
    - apply_health_regen: Apply Hermes health regen bonus

  4. Design
    - All modifiers are server-authoritative
    - No god switching after character creation
    - Asymmetric gameplay based on chosen faction
*/

-- ============================================================================
-- CREATE GOD MODIFIERS FUNCTION
-- ============================================================================
CREATE OR REPLACE FUNCTION apply_god_modifiers(
  faction TEXT,
  modifier_type TEXT,
  base_value NUMERIC DEFAULT 0
)
RETURNS NUMERIC AS $$
BEGIN
  CASE modifier_type
    -- ATTACK MODIFIERS
    WHEN 'attack' THEN
      CASE faction
        WHEN 'Ares' THEN RETURN base_value * 1.20;
        ELSE RETURN base_value;
      END CASE;
    
    -- DEFENSE MODIFIERS
    WHEN 'defense' THEN
      CASE faction
        WHEN 'Athena' THEN RETURN base_value * 1.15;
        ELSE RETURN base_value;
      END CASE;
    
    -- GOLD MODIFIERS (Work and Quest rewards)
    WHEN 'gold' THEN
      CASE faction
        WHEN 'Zeus' THEN RETURN base_value * 1.10;
        ELSE RETURN base_value;
      END CASE;
    
    -- PVP VARIANCE (Zeus gets higher variance)
    WHEN 'pvp_variance' THEN
      CASE faction
        WHEN 'Zeus' THEN RETURN 15; -- Higher variance (0-15 instead of 0-10)
        ELSE RETURN 10; -- Standard variance
      END CASE;
    
    -- RESOURCE LOSS ON DEFEAT (Athena reduces, Ares increases)
    WHEN 'resource_loss' THEN
      CASE faction
        WHEN 'Athena' THEN RETURN base_value * 0.75; -- 25% reduction
        WHEN 'Ares' THEN RETURN base_value * 1.10; -- 10% increase
        ELSE RETURN base_value;
      END CASE;
    
    -- TURN CAP (Hermes gets bonus)
    WHEN 'turn_cap' THEN
      CASE faction
        WHEN 'Hermes' THEN RETURN 90;
        ELSE RETURN 80;
      END CASE;
    
    -- HEALTH REGEN (Hermes gets +50%)
    WHEN 'health_regen' THEN
      CASE faction
        WHEN 'Hermes' THEN RETURN base_value * 1.5;
        ELSE RETURN base_value;
      END CASE;
    
    ELSE
      RETURN base_value;
  END CASE;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

GRANT EXECUTE ON FUNCTION apply_god_modifiers(TEXT, TEXT, NUMERIC) TO authenticated;

-- ============================================================================
-- UPDATE ACTION: WORK (Add Zeus Gold Bonus)
-- ============================================================================
CREATE OR REPLACE FUNCTION action_work(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_gold_gained INTEGER;
  v_base_gold NUMERIC;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Calculate base reward
  v_base_gold := (10 + (v_player.level * 2)) * (0.8 + (random() * 0.4));
  
  -- Apply god modifier (Zeus gets +10%)
  v_gold_gained := FLOOR(apply_god_modifiers(v_player.faction, 'gold', v_base_gold));
  
  UPDATE players
  SET 
    gold = gold + v_gold_gained,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  v_result_text := format('You worked hard and earned %s gold.', v_gold_gained);
  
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
-- UPDATE ACTION: QUEST (Add Zeus Gold Bonus)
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
  v_base_gold NUMERIC := 0;
  v_gold_gained INTEGER := 0;
  v_health_lost INTEGER := 0;
  v_result_text TEXT;
  v_level_up_result JSON;
  v_new_level INTEGER;
  v_new_xp INTEGER;
  v_levels_gained INTEGER;
  v_log_id UUID;
BEGIN
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  IF v_player.turns < 5 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 5 turns.');
  END IF;
  
  SELECT SUM(weight) INTO v_total_weight
  FROM quests
  WHERE min_level <= v_player.level;
  
  IF v_total_weight IS NULL OR v_total_weight = 0 THEN
    RETURN json_build_object('error', 'No available quests');
  END IF;
  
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
  
  v_is_success := random() < 0.7;
  
  IF v_is_success THEN
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_base_gold := v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min));
    
    -- Apply god modifier (Zeus gets +10% gold)
    v_gold_gained := FLOOR(apply_god_modifiers(v_player.faction, 'gold', v_base_gold));
    
    v_result_text := format('%s\n\n%s\n\n%s\n\nRewards: %s XP, %s Gold', 
      v_quest.name, v_quest.description, v_quest.success_text, v_xp_gained, v_gold_gained);
  ELSE
    v_health_lost := FLOOR(1 + (random() * 3))::INTEGER;
    v_result_text := format('%s\n\n%s\n\n%s\n\n[FAILURE PENALTY] You lost %s health from your injuries.', 
      v_quest.name, v_quest.description, v_quest.failure_text, v_health_lost);
  END IF;
  
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;
  
  IF v_levels_gained > 0 THEN
    v_result_text := v_result_text || format('\n\nLevel Up! You are now level %s!', v_new_level);
  END IF;
  
  UPDATE players
  SET 
    xp = v_new_xp,
    level = v_new_level,
    gold = gold + v_gold_gained,
    health = GREATEST(1, health - v_health_lost),
    max_health = CASE WHEN v_levels_gained > 0 THEN max_health + (v_levels_gained * 10) ELSE max_health END,
    attack = CASE WHEN v_levels_gained > 0 THEN attack + v_levels_gained ELSE attack END,
    defense = CASE WHEN v_levels_gained > 0 THEN defense + v_levels_gained ELSE defense END,
    turns = turns - 5,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'quest',
    v_result_text,
    json_build_object('xp', v_xp_gained, 'gold', v_gold_gained, 'levelsGained', v_levels_gained)::jsonb,
    json_build_object('turns', 5, 'health', v_health_lost)::jsonb,
    v_is_success
  )
  RETURNING id INTO v_log_id;
  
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
      'healthLost', v_health_lost,
      'levelUp', v_levels_gained > 0,
      'newLevel', v_new_level
    )
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- UPDATE ACTION: PVP ATTACK (Add All God Combat Modifiers)
-- ============================================================================
CREATE OR REPLACE FUNCTION action_pvp_attack(player_uuid UUID, target_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_target players;
  v_battle_seed TEXT;
  v_attacker_power NUMERIC;
  v_defender_power NUMERIC;
  v_attacker_variance INTEGER;
  v_defender_variance INTEGER;
  v_is_victory BOOLEAN;
  v_is_retaliation BOOLEAN := false;
  v_retaliation_bonus NUMERIC := 0;
  v_winner_id UUID;
  v_base_gold_stolen NUMERIC;
  v_base_food_stolen NUMERIC;
  v_base_wood_stolen NUMERIC;
  v_base_stone_stolen NUMERIC;
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_attacker_health_lost INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_log_id UUID;
  v_battle_log_id UUID;
BEGIN
  IF player_uuid = target_uuid THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;
  
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  IF v_player.turns < 6 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 6 turns.');
  END IF;
  
  SELECT * INTO v_target FROM players WHERE id = target_uuid;
  
  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;
  
  IF v_player.last_attacked_by = target_uuid 
     AND v_player.last_attacked_at IS NOT NULL 
     AND (NOW() - v_player.last_attacked_at) < INTERVAL '2 hours' THEN
    v_is_retaliation := true;
    v_retaliation_bonus := 0.10;
  END IF;
  
  v_battle_seed := player_uuid::TEXT || '-' || target_uuid::TEXT || '-' || extract(epoch from now())::TEXT;
  
  -- Get god-specific variance
  v_attacker_variance := apply_god_modifiers(v_player.faction, 'pvp_variance', 0)::INTEGER;
  v_defender_variance := apply_god_modifiers(v_target.faction, 'pvp_variance', 0)::INTEGER;
  
  -- Calculate combat power with god modifiers
  v_attacker_power := apply_god_modifiers(v_player.faction, 'attack', v_player.attack::NUMERIC) 
                      + v_player.level 
                      + FLOOR(seeded_random(v_battle_seed) * v_attacker_variance);
  v_attacker_power := v_attacker_power * (1 + v_retaliation_bonus);
  
  v_defender_power := apply_god_modifiers(v_target.faction, 'defense', v_target.defense::NUMERIC) 
                      + v_target.level 
                      + FLOOR(seeded_random(v_battle_seed || 'def') * v_defender_variance);
  
  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN player_uuid ELSE target_uuid END;
  
  IF v_is_victory THEN
    -- Calculate base loot
    v_base_gold_stolen := v_target.gold * 0.1;
    v_base_food_stolen := v_target.food * 0.05;
    v_base_wood_stolen := v_target.wood * 0.05;
    v_base_stone_stolen := v_target.stone * 0.05;
    
    -- Apply god modifiers to defender's losses (Athena reduces, Ares increases)
    v_gold_stolen := FLOOR(apply_god_modifiers(v_target.faction, 'resource_loss', v_base_gold_stolen));
    v_food_stolen := FLOOR(apply_god_modifiers(v_target.faction, 'resource_loss', v_base_food_stolen));
    v_wood_stolen := FLOOR(apply_god_modifiers(v_target.faction, 'resource_loss', v_base_wood_stolen));
    v_stone_stolen := FLOOR(apply_god_modifiers(v_target.faction, 'resource_loss', v_base_stone_stolen));
    
    v_battle_text := format(
      '%s launched %s attack on %s! With %s attack power against %s defense, %s emerged victorious! Plundered: %s gold, %s food, %s wood, %s stone.',
      v_player.username,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username, 
      FLOOR(v_attacker_power), 
      FLOOR(v_defender_power), 
      v_player.username,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen
    );
    
    UPDATE players
    SET 
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      turns = turns - 6,
      updated_at = NOW()
    WHERE id = player_uuid;
    
    UPDATE players
    SET 
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      last_attacked_by = player_uuid,
      last_attacked_at = NOW()
    WHERE id = target_uuid;
  ELSE
    v_attacker_health_lost := FLOOR(1 + (random() * 2))::INTEGER;
    
    v_battle_text := format(
      '%s attacked %s, but %s''s defenses held strong! With only %s attack power against %s defense, the assault was repelled. %s retreated wounded, losing %s health.',
      v_player.username, 
      v_target.username, 
      v_target.username, 
      FLOOR(v_attacker_power), 
      FLOOR(v_defender_power), 
      v_player.username,
      v_attacker_health_lost
    );
    
    UPDATE players
    SET 
      turns = turns - 6,
      health = GREATEST(1, health - v_attacker_health_lost),
      updated_at = NOW()
    WHERE id = player_uuid;

    UPDATE players
    SET 
      last_attacked_by = player_uuid,
      last_attacked_at = NOW()
    WHERE id = target_uuid;
  END IF;
  
  INSERT INTO battle_logs (
    attacker_id, defender_id, attacker_username, defender_username,
    winner_id, attacker_power, defender_power,
    gold_stolen, food_stolen, wood_stolen, stone_stolen,
    battle_seed, battle_text
  )
  VALUES (
    player_uuid, target_uuid, v_player.username, v_target.username,
    v_winner_id, FLOOR(v_attacker_power), FLOOR(v_defender_power),
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
    v_battle_seed, v_battle_text
  )
  RETURNING id INTO v_battle_log_id;
  
  v_result_text := v_battle_text;
  
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'pvp_attack',
    v_result_text,
    json_build_object('gold', v_gold_stolen, 'food', v_food_stolen, 'wood', v_wood_stolen, 'stone', v_stone_stolen)::jsonb,
    json_build_object('turns', 6, 'health', v_attacker_health_lost)::jsonb,
    v_is_victory
  )
  RETURNING id INTO v_log_id;
  
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'battle', json_build_object(
      'victory', v_is_victory,
      'retaliation', v_is_retaliation,
      'attackerPower', FLOOR(v_attacker_power),
      'defenderPower', FLOOR(v_defender_power),
      'healthLost', v_attacker_health_lost,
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

-- ============================================================================
-- UPDATE TURN REGEN (Add Hermes Turn Cap Bonus)
-- ============================================================================
CREATE OR REPLACE FUNCTION apply_turn_regen(player_uuid UUID)
RETURNS players AS $$
DECLARE
  player_record players;
  elapsed_minutes NUMERIC;
  turns_to_add INTEGER;
  minutes_passed INTEGER;
  turn_cap INTEGER;
  new_turns INTEGER;
  new_last_turn_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  -- Get faction-specific turn cap (Hermes gets 90, others get 80)
  turn_cap := apply_god_modifiers(player_record.faction, 'turn_cap', 0)::INTEGER;
  
  IF player_record.turns >= turn_cap THEN
    RETURN player_record;
  END IF;
  
  elapsed_minutes := EXTRACT(EPOCH FROM (NOW() - player_record.last_turn_at)) / 60;
  
  minutes_passed := FLOOR(elapsed_minutes / 12)::INTEGER;
  
  IF minutes_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  turns_to_add := LEAST(minutes_passed, turn_cap - player_record.turns);
  
  IF turns_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  new_turns := LEAST(player_record.turns + turns_to_add, turn_cap);
  
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '12 minutes');
  
  UPDATE players
  SET 
    turns = new_turns,
    last_turn_at = new_last_turn_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- UPDATE HEALTH REGEN (Add Hermes Health Regen Bonus)
-- ============================================================================
CREATE OR REPLACE FUNCTION apply_health_regen(player_uuid UUID)
RETURNS players AS $$
DECLARE
  player_record players;
  elapsed_hours NUMERIC;
  base_health_to_add NUMERIC;
  health_to_add INTEGER;
  hours_passed INTEGER;
  new_health INTEGER;
  new_last_health_regen_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  IF player_record.health >= player_record.max_health THEN
    RETURN player_record;
  END IF;
  
  elapsed_hours := EXTRACT(EPOCH FROM (NOW() - player_record.last_health_regen_at)) / 3600;
  
  hours_passed := FLOOR(elapsed_hours)::INTEGER;
  
  IF hours_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Apply god modifier (Hermes gets +50% health regen)
  base_health_to_add := apply_god_modifiers(player_record.faction, 'health_regen', hours_passed::NUMERIC);
  health_to_add := FLOOR(LEAST(base_health_to_add, player_record.max_health - player_record.health))::INTEGER;
  
  IF health_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  new_health := LEAST(player_record.health + health_to_add, player_record.max_health);
  
  -- Calculate time advancement based on actual health added (accounting for Hermes bonus)
  new_last_health_regen_at := player_record.last_health_regen_at + (hours_passed * INTERVAL '1 hour');
  
  UPDATE players
  SET 
    health = new_health,
    last_health_regen_at = new_last_health_regen_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$ LANGUAGE plpgsql;
