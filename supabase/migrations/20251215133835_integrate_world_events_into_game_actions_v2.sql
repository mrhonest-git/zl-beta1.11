/*
  # Integrate World Events into Game Actions v2

  ## Overview
  Updates game action functions to generate world events when significant events occur.

  ## Changes

  ### Quest and PvP Death/Incapacitation
  - When player health reaches 0, they are considered incapacitated
  - Generate world event for player incapacitation

  ### Clan Events
  - Generate world event when clan is created
  - Generate world event when clan rally is used

  ## Event Types
  - player_incapacitated: When a player's health reaches 0
  - clan_created: When a new clan is formed
  - clan_rally: When a clan uses rally ability
*/

-- Drop existing functions to recreate with world event integration
DROP FUNCTION IF EXISTS clan_create(uuid, text, text, text);
DROP FUNCTION IF EXISTS clan_rally(uuid);
DROP FUNCTION IF EXISTS action_quest(uuid);
DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

-- Update clan_create to generate world event
CREATE FUNCTION clan_create(
  p_player_id uuid,
  p_name text,
  p_description text,
  p_clan_type text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_level integer;
  v_player_gold integer;
  v_player_name text;
  v_existing_clan uuid;
  v_new_clan_id uuid;
  v_result json;
BEGIN
  -- Verify player exists and get stats
  SELECT level, gold, username INTO v_player_level, v_player_gold, v_player_name
  FROM players
  WHERE id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found');
  END IF;

  -- Check level requirement
  IF v_player_level < 10 THEN
    RETURN json_build_object('success', false, 'message', 'You must be level 10 or higher to create a clan');
  END IF;

  -- Check gold requirement
  IF v_player_gold < 250 THEN
    RETURN json_build_object('success', false, 'message', 'Clan creation costs 250 gold');
  END IF;

  -- Check if player is already in a clan
  SELECT clan_id INTO v_existing_clan
  FROM clan_members
  WHERE player_id = p_player_id;

  IF FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are already in a clan');
  END IF;

  -- Validate clan type
  IF p_clan_type NOT IN ('WAR', 'DEFENSE', 'PROSPERITY') THEN
    RETURN json_build_object('success', false, 'message', 'Invalid clan type. Must be WAR, DEFENSE, or PROSPERITY');
  END IF;

  -- Create clan
  INSERT INTO clans (name, description, leader_id, clan_type, member_count)
  VALUES (p_name, p_description, p_player_id, p_clan_type, 1)
  RETURNING id INTO v_new_clan_id;

  -- Add creator as leader
  INSERT INTO clan_members (clan_id, player_id, role)
  VALUES (v_new_clan_id, p_player_id, 'Leader');

  -- Deduct gold
  UPDATE players
  SET gold = gold - 250
  WHERE id = p_player_id;

  -- Log creation
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_new_clan_id, 'created', format('Clan founded by %s', v_player_name));

  -- Generate world event
  PERFORM write_world_event(
    'clan_created',
    format('The %s clan "%s" has been founded by %s.', p_clan_type, p_name, v_player_name),
    p_player_id,
    v_new_clan_id
  );

  RETURN json_build_object(
    'success', true, 
    'message', format('Clan "%s" created successfully!', p_name),
    'clan_id', v_new_clan_id
  );
END;
$$;

-- Update clan_rally to generate world event
CREATE FUNCTION clan_rally(p_player_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id uuid;
  v_clan_name text;
  v_role text;
  v_last_rally timestamptz;
  v_member_count integer;
  v_player_name text;
BEGIN
  -- Get clan and role
  SELECT cm.clan_id, cm.role, c.name INTO v_clan_id, v_role, v_clan_name
  FROM clan_members cm
  JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can rally the clan');
  END IF;

  -- Check cooldown
  SELECT last_rally_at INTO v_last_rally
  FROM clans
  WHERE id = v_clan_id;

  IF v_last_rally IS NOT NULL AND v_last_rally + interval '24 hours' > now() THEN
    RETURN json_build_object('success', false, 'message', 
      format('Rally can be used again in %s', 
        to_char((v_last_rally + interval '24 hours') - now(), 'HH24:MI:SS')));
  END IF;

  -- Get player name and member count
  SELECT username INTO v_player_name FROM players WHERE id = p_player_id;
  SELECT COUNT(*) INTO v_member_count FROM clan_members WHERE clan_id = v_clan_id;

  -- Grant +1 turn to all clan members (respecting cap)
  UPDATE players p
  SET turns = LEAST(
    turns + 1,
    CASE 
      WHEN p.faction = 'Hermes' THEN 90
      ELSE 80
    END
  )
  FROM clan_members cm
  WHERE cm.clan_id = v_clan_id AND cm.player_id = p.id;

  -- Update clan rally timestamp
  UPDATE clans
  SET last_rally_at = now()
  WHERE id = v_clan_id;

  -- Log rally
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'rally', format('%s rallied the clan! All members gained +1 turn.', v_player_name));

  -- Generate world event
  PERFORM write_world_event(
    'clan_rally',
    format('%s of clan "%s" has rallied their forces. All %s members gained a burst of energy.', 
      v_player_name, v_clan_name, v_member_count),
    p_player_id,
    v_clan_id
  );

  RETURN json_build_object(
    'success', true, 
    'message', format('Rally successful! All %s clan members gained +1 turn', v_member_count)
  );
END;
$$;

-- Update action_quest to check for incapacitation and generate world event
CREATE FUNCTION action_quest(player_uuid UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_quest quests;
  v_total_weight INTEGER;
  v_random_value NUMERIC;
  v_is_success BOOLEAN;
  v_xp_gained INTEGER := 0;
  v_gold_gained INTEGER := 0;
  v_health_lost INTEGER := 0;
  v_result_text TEXT;
  v_level_up_result JSON;
  v_new_level INTEGER;
  v_new_xp INTEGER;
  v_levels_gained INTEGER;
  v_log_id UUID;
  v_final_health INTEGER;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  -- Check turns
  IF v_player.turns < 5 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 5 turns.');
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
    -- On failure: lose 1-3 health
    v_health_lost := FLOOR(1 + (random() * 3))::INTEGER;
    v_result_text := format('%s\n\n%s\n\n%s\n\n[FAILURE PENALTY] You lost %s health from your injuries.', 
      v_quest.name, v_quest.description, v_quest.failure_text, v_health_lost);
  END IF;
  
  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;
  
  IF v_levels_gained > 0 THEN
    v_result_text := v_result_text || format('\n\nLevel Up! You are now level %s!', v_new_level);
  END IF;
  
  -- Calculate final health (can go to 0)
  v_final_health := GREATEST(0, v_player.health - v_health_lost);
  
  -- Update player (health can reach 0)
  UPDATE players
  SET 
    xp = v_new_xp,
    level = v_new_level,
    gold = gold + v_gold_gained,
    health = v_final_health,
    max_health = CASE WHEN v_levels_gained > 0 THEN max_health + (v_levels_gained * 10) ELSE max_health END,
    attack = CASE WHEN v_levels_gained > 0 THEN attack + v_levels_gained ELSE attack END,
    defense = CASE WHEN v_levels_gained > 0 THEN defense + v_levels_gained ELSE defense END,
    turns = turns - 5,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Check for incapacitation (health reaches 0)
  IF v_final_health = 0 THEN
    v_result_text := v_result_text || format('\n\n[INCAPACITATED] You have been grievously wounded and lost consciousness. You must rest to recover.');
    
    -- Generate world event for incapacitation
    PERFORM write_world_event(
      'player_incapacitated',
      format('%s has been incapacitated during a perilous quest. They lie wounded and require time to recover.', v_player.username),
      player_uuid,
      NULL
    );
  END IF;
  
  -- Log action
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
      'healthLost', v_health_lost,
      'incapacitated', v_final_health = 0,
      'levelUp', v_levels_gained > 0,
      'newLevel', v_new_level
    )
  );
END;
$$;

-- Update action_pvp_attack to check for incapacitation and generate world event
CREATE FUNCTION action_pvp_attack(player_uuid UUID, target_uuid UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_target players;
  v_battle_seed TEXT;
  v_attacker_power INTEGER;
  v_defender_power INTEGER;
  v_base_attacker_power INTEGER;
  v_is_victory BOOLEAN;
  v_is_retaliation BOOLEAN := false;
  v_retaliation_bonus NUMERIC := 0;
  v_winner_id UUID;
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_attacker_health_lost INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_log_id UUID;
  v_battle_log_id UUID;
  v_final_health INTEGER;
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

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);
  
  -- Check turns
  IF v_player.turns < 6 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 6 turns.');
  END IF;
  
  -- Get target
  SELECT * INTO v_target FROM players WHERE id = target_uuid;
  
  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;
  
  -- Check for retaliation window (2 hours)
  IF v_player.last_attacked_by = target_uuid 
     AND v_player.last_attacked_at IS NOT NULL 
     AND (NOW() - v_player.last_attacked_at) < INTERVAL '2 hours' THEN
    v_is_retaliation := true;
    v_retaliation_bonus := 0.10;
  END IF;
  
  -- Generate battle seed
  v_battle_seed := player_uuid::TEXT || '-' || target_uuid::TEXT || '-' || extract(epoch from now())::TEXT;
  
  -- Calculate combat power (with retaliation bonus)
  v_base_attacker_power := v_player.attack + v_player.level + FLOOR(seeded_random(v_battle_seed) * 10);
  v_attacker_power := FLOOR(v_base_attacker_power * (1 + v_retaliation_bonus));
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
      '%s launched %s attack on %s! With %s attack power against %s defense, %s emerged victorious! Plundered: %s gold, %s food, %s wood, %s stone.',
      v_player.username,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username, 
      v_attacker_power, 
      v_defender_power, 
      v_player.username,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen
    );
    
    -- Update attacker (winner)
    UPDATE players
    SET 
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      turns = turns - 6,
      updated_at = NOW()
    WHERE id = player_uuid;
    
    -- Update defender (loser) - loses resources AND gets tracked for retaliation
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
    -- Attacker loses: take 1-2 health damage
    v_attacker_health_lost := FLOOR(1 + (random() * 2))::INTEGER;
    
    v_battle_text := format(
      '%s attacked %s, but %s''s defenses held strong! With only %s attack power against %s defense, the assault was repelled. %s retreated wounded, losing %s health.',
      v_player.username, 
      v_target.username, 
      v_target.username, 
      v_attacker_power, 
      v_defender_power, 
      v_player.username,
      v_attacker_health_lost
    );
    
    -- Calculate final health (can go to 0)
    v_final_health := GREATEST(0, v_player.health - v_attacker_health_lost);
    
    -- Update attacker (lose turns AND health, can reach 0)
    UPDATE players
    SET 
      turns = turns - 6,
      health = v_final_health,
      updated_at = NOW()
    WHERE id = player_uuid;

    -- Check for incapacitation
    IF v_final_health = 0 THEN
      v_battle_text := v_battle_text || format(' %s was grievously wounded and collapsed unconscious.', v_player.username);
      
      -- Generate world event for incapacitation
      PERFORM write_world_event(
        'player_incapacitated',
        format('%s has been incapacitated in battle against %s. They lie wounded on the battlefield.', 
          v_player.username, v_target.username),
        player_uuid,
        NULL
      );
    END IF;

    -- Update defender - track for potential retaliation
    UPDATE players
    SET 
      last_attacked_by = player_uuid,
      last_attacked_at = NOW()
    WHERE id = target_uuid;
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
    json_build_object('turns', 6, 'health', v_attacker_health_lost)::jsonb,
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
      'retaliation', v_is_retaliation,
      'attackerPower', v_attacker_power,
      'defenderPower', v_defender_power,
      'healthLost', v_attacker_health_lost,
      'incapacitated', NOT v_is_victory AND v_final_health = 0,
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
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION clan_create(uuid, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION clan_rally(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION action_quest(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION action_pvp_attack(UUID, UUID) TO authenticated;