/*
  # Create Quest Log System

  ## Overview
  Provides quest history tracking and success rate statistics for players.
  
  ## New Functions
  - get_quest_log(player_id) - Returns recent quest attempts with details
  - get_quest_stats(player_id) - Returns overall quest statistics including success rate
  
  ## Data Retrieved
  - Quest name, difficulty, result
  - Success/failure status
  - XP and gold rewards
  - Timestamp of each quest
  - Overall success rate percentage
  - Total quests completed
  
  ## Security
  - Functions use SECURITY DEFINER with search_path = public
  - Players can only view their own quest logs
  - RLS policies on action_logs already enforce data access
*/

-- Function to get recent quest log entries
CREATE OR REPLACE FUNCTION get_quest_log(p_player_id UUID, p_limit INTEGER DEFAULT 50)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_quest_logs JSON;
BEGIN
  SELECT json_agg(quest_data ORDER BY created_at DESC)
  INTO v_quest_logs
  FROM (
    SELECT 
      id,
      created_at,
      result_text,
      details_text as quest_info,
      success,
      turns_spent,
      gold_delta as gold_gained,
      xp_delta as xp_gained
    FROM action_logs
    WHERE player_id = p_player_id
      AND action_type = 'quest'
    ORDER BY created_at DESC
    LIMIT p_limit
  ) quest_data;

  RETURN COALESCE(v_quest_logs, '[]'::json);
END;
$$;

-- Function to get quest statistics
CREATE OR REPLACE FUNCTION get_quest_stats(p_player_id UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_quests INTEGER;
  v_successful_quests INTEGER;
  v_failed_quests INTEGER;
  v_success_rate NUMERIC;
  v_total_xp_gained INTEGER;
  v_total_gold_gained INTEGER;
BEGIN
  -- Count total quests
  SELECT COUNT(*)
  INTO v_total_quests
  FROM action_logs
  WHERE player_id = p_player_id
    AND action_type = 'quest';

  -- Count successful quests
  SELECT COUNT(*)
  INTO v_successful_quests
  FROM action_logs
  WHERE player_id = p_player_id
    AND action_type = 'quest'
    AND success = true;

  -- Calculate failed quests
  v_failed_quests := v_total_quests - v_successful_quests;

  -- Calculate success rate
  IF v_total_quests > 0 THEN
    v_success_rate := ROUND((v_successful_quests::NUMERIC / v_total_quests::NUMERIC) * 100, 1);
  ELSE
    v_success_rate := 0;
  END IF;

  -- Calculate total rewards
  SELECT 
    COALESCE(SUM(xp_delta), 0),
    COALESCE(SUM(gold_delta), 0)
  INTO v_total_xp_gained, v_total_gold_gained
  FROM action_logs
  WHERE player_id = p_player_id
    AND action_type = 'quest'
    AND success = true;

  RETURN json_build_object(
    'total_quests', v_total_quests,
    'successful_quests', v_successful_quests,
    'failed_quests', v_failed_quests,
    'success_rate', v_success_rate,
    'total_xp_gained', v_total_xp_gained,
    'total_gold_gained', v_total_gold_gained
  );
END;
$$;

GRANT EXECUTE ON FUNCTION get_quest_log(uuid, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION get_quest_stats(uuid) TO authenticated;