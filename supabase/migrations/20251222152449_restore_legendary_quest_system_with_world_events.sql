/*
  # Restore Legendary Quest System with World Events

  1. Changes
    - Restores 0.05% legendary quest trigger rate (1 in 2,000)
    - Legendary quests = epic difficulty quests with weight=0
    - Regular quests = all quests with weight>0
    - Returns 'legendary' flag to frontend when triggered
    - Creates world events when legendary quests occur
    - Makes legendary quests visually obvious with special formatting

  2. Legendary Quest System
    - 0.05% chance on each quest action
    - Selects from epic difficulty quests (weight=0)
    - 3-5x reward multiplier
    - Special narrative formatting
    - World event announces to all players

  3. Security
    - No RLS changes needed
    - Maintains existing security model
*/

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
  v_min_quest_level INTEGER;
  v_success_rate NUMERIC;
  v_base_success_rate NUMERIC;
  v_attack_modifier NUMERIC;
  v_avg_attack NUMERIC;
  v_is_legendary BOOLEAN := FALSE;
  v_legendary_multiplier NUMERIC;
  v_world_event_text TEXT;
  v_health_lost INTEGER := 0;
  v_final_health INTEGER;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Check turns
  IF v_player.turns < 5 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 5 turns.');
  END IF;

  -- LEGENDARY QUEST ROLL: 0.05% chance (1 in 2,000)
  IF random() < 0.0005 THEN
    v_is_legendary := TRUE;
    v_legendary_multiplier := 3.0 + (random() * 2.0); -- 3-5x multiplier

    -- Select a legendary quest (epic difficulty, weight=0)
    SELECT * INTO v_quest
    FROM quests
    WHERE difficulty = 'epic' AND weight = 0 AND min_level <= v_player.level
    ORDER BY random()
    LIMIT 1;

    -- If no legendary quest found, fall through to normal quests
    IF v_quest IS NULL THEN
      v_is_legendary := FALSE;
    END IF;
  END IF;

  -- If not legendary, select regular quest
  IF NOT v_is_legendary THEN
    -- Calculate appropriate quest level range
    v_min_quest_level := GREATEST(1, v_player.level - 2);

    -- Get available quests within level range (exclude legendary ones with weight=0)
    SELECT SUM(weight) INTO v_total_weight
    FROM quests
    WHERE min_level >= v_min_quest_level
      AND min_level <= v_player.level + 1
      AND weight > 0;

    -- Fallback: if no quests in range, allow any quest at or below player level
    IF v_total_weight IS NULL OR v_total_weight = 0 THEN
      SELECT SUM(weight) INTO v_total_weight
      FROM quests
      WHERE min_level <= v_player.level
        AND weight > 0;
    END IF;

    IF v_total_weight IS NULL OR v_total_weight = 0 THEN
      RETURN json_build_object('error', 'No available quests');
    END IF;

    -- Weighted random selection from level-appropriate quests
    v_random_value := random() * v_total_weight;

    SELECT * INTO v_quest
    FROM (
      SELECT *, SUM(weight) OVER (ORDER BY id) as cumulative_weight
      FROM quests
      WHERE min_level >= v_min_quest_level
        AND min_level <= v_player.level + 1
        AND weight > 0
    ) q
    WHERE cumulative_weight >= v_random_value
    ORDER BY cumulative_weight
    LIMIT 1;

    -- Fallback if no quest selected
    IF v_quest IS NULL THEN
      SELECT * INTO v_quest
      FROM (
        SELECT *, SUM(weight) OVER (ORDER BY id) as cumulative_weight
        FROM quests
        WHERE min_level <= v_player.level
          AND weight > 0
      ) q
      WHERE cumulative_weight >= v_random_value
      ORDER BY cumulative_weight
      LIMIT 1;
    END IF;
  END IF;

  -- Calculate average attack across all players
  SELECT AVG(attack) INTO v_avg_attack FROM players;

  -- Calculate attack modifier (-10% to +10% based on player vs average)
  v_attack_modifier := 0;
  IF v_avg_attack > 0 THEN
    v_attack_modifier := LEAST(0.10, GREATEST(-0.10, (v_player.attack - v_avg_attack) / v_avg_attack * 0.2));
  END IF;

  -- Base success rate (75-85%)
  v_base_success_rate := 0.75 + (random() * 0.10);

  -- Apply attack modifier and cap between 60% and 95%
  v_success_rate := LEAST(0.95, GREATEST(0.60, v_base_success_rate + v_attack_modifier));

  -- Legendary quests have slightly better success rate (+5%)
  IF v_is_legendary THEN
    v_success_rate := LEAST(0.95, v_success_rate + 0.05);
  END IF;

  -- Determine success
  v_is_success := random() < v_success_rate;

  IF v_is_success THEN
    -- Calculate base rewards
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_gold_gained := FLOOR(v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min)));

    -- Apply legendary multiplier
    IF v_is_legendary THEN
      v_xp_gained := FLOOR(v_xp_gained * v_legendary_multiplier);
      v_gold_gained := FLOOR(v_gold_gained * v_legendary_multiplier);
      
      -- Format legendary success message
      v_result_text := v_quest.success_text;

      -- Create world event for legendary quest success
      v_world_event_text := format(
        '✨ LEGENDARY ACHIEVEMENT! %s has successfully completed "%s", one of the rarest challenges in the realm! The gods themselves take notice of this incredible feat.',
        v_player.username,
        v_quest.name
      );

      INSERT INTO world_events (event_type, public_text, related_player_id)
      VALUES ('LEGENDARY_QUEST_SUCCESS', v_world_event_text, player_uuid);
    ELSE
      v_result_text := v_quest.success_text;
    END IF;
  ELSE
    -- Quest failed - calculate health loss
    v_health_lost := FLOOR(1 + (random() * 2))::INTEGER;

    -- Legendary quest failures hurt more
    IF v_is_legendary THEN
      v_health_lost := v_health_lost * 3;
      v_result_text := v_quest.failure_text;

      -- Create world event for legendary quest attempt
      v_world_event_text := format(
        '⚡ LEGENDARY CHALLENGE! %s has encountered "%s", one of the rarest trials in existence! Though they did not succeed, their courage in facing such a challenge is recognized across the realm.',
        v_player.username,
        v_quest.name
      );

      INSERT INTO world_events (event_type, public_text, related_player_id)
      VALUES ('LEGENDARY_QUEST_FAIL', v_world_event_text, player_uuid);
    ELSE
      v_result_text := v_quest.failure_text;
    END IF;
  END IF;

  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;

  -- Calculate final health
  v_final_health := GREATEST(0, v_player.health - v_health_lost);

  -- Update player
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

  -- Log action with correct column names
  INSERT INTO action_logs (
    player_id,
    action_type,
    result_text,
    details_text,
    success,
    turns_spent,
    gold_delta,
    xp_delta,
    health_delta
  )
  VALUES (
    player_uuid,
    'quest',
    v_result_text,
    v_quest.name || CASE WHEN v_is_legendary THEN ' ✨ LEGENDARY ✨' ELSE '' END,
    v_is_success,
    5,
    v_gold_gained,
    v_xp_gained,
    -v_health_lost
  )
  RETURNING id INTO v_log_id;

  -- Return response with legendary flag
  RETURN json_build_object(
    'success', v_is_success,
    'message', v_result_text,
    'quest_name', v_quest.name,
    'quest_description', v_quest.description,
    'legendary', v_is_legendary,
    'xp_gained', v_xp_gained,
    'gold_gained', v_gold_gained,
    'health_lost', v_health_lost,
    'new_level', v_new_level,
    'new_xp', v_new_xp,
    'levels_gained', v_levels_gained,
    'success_rate', ROUND(v_success_rate * 100, 1),
    'attack_modifier', ROUND(v_attack_modifier * 100, 1),
    'log_id', v_log_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp;