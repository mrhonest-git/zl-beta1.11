/*
  # Fix Quest Selection to Be Level-Appropriate
  
  1. Problem
    - Currently players can get ANY quest where min_level <= their level
    - A level 8 player can get level 1 easy quests (18 XP) when they need 6400 XP to level
    - This makes questing a complete waste of turns at higher levels
  
  2. Solution
    - Prioritize quests within player's level range
    - Select quests where: min_level <= player_level <= (min_level + 3)
    - This ensures level 8 players get level 5-8 quests (hard/epic)
    - Level 1 players still get level 1-4 quests (easy/medium)
    - Keeps progression meaningful and rewarding
  
  3. Examples
    - Level 1: Gets quests with min_level 1-4 (easy/medium)
    - Level 5: Gets quests with min_level 2-5 (medium/hard)
    - Level 8: Gets quests with min_level 5-8 (hard/epic)
    - Level 10: Gets quests with min_level 7-10 (hard/epic)
  
  4. Security
    - No RLS changes needed
    - Maintains existing access controls
*/

-- Update quest selection to be level-appropriate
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
  
  -- Calculate appropriate quest level range
  -- Players should get quests from (level - 2) to (level + 1), minimum of 1
  v_min_quest_level := GREATEST(1, v_player.level - 2);
  
  -- Get available quests within level range
  SELECT SUM(weight) INTO v_total_weight
  FROM quests
  WHERE min_level >= v_min_quest_level 
    AND min_level <= v_player.level + 1;
  
  -- Fallback: if no quests in range, allow any quest at or below player level
  IF v_total_weight IS NULL OR v_total_weight = 0 THEN
    SELECT SUM(weight) INTO v_total_weight
    FROM quests
    WHERE min_level <= v_player.level;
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
  
  -- Determine success (80% base chance)
  v_is_success := random() < 0.80;
  
  IF v_is_success THEN
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_gold_gained := FLOOR(v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min)));
    v_result_text := v_quest.success_text;
  ELSE
    v_result_text := v_quest.failure_text;
  END IF;
  
  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;
  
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
    turns = turns - 5,
    last_action = NOW(),
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, details, xp_delta)
  VALUES (
    player_uuid,
    'quest',
    json_build_object(
      'quest_name', v_quest.name,
      'difficulty', v_quest.difficulty,
      'success', v_is_success,
      'xp_gained', v_xp_gained,
      'gold_gained', v_gold_gained,
      'levels_gained', v_levels_gained
    ),
    v_xp_gained
  )
  RETURNING id INTO v_log_id;
  
  -- Return success
  RETURN json_build_object(
    'success', true,
    'message', v_result_text,
    'quest_name', v_quest.name,
    'quest_description', v_quest.description,
    'difficulty', v_quest.difficulty,
    'xp_gained', v_xp_gained,
    'gold_gained', v_gold_gained,
    'new_level', v_new_level,
    'new_xp', v_new_xp,
    'levels_gained', v_levels_gained,
    'log_id', v_log_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp;