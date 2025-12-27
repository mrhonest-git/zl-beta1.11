/*
  # Fix action_train function and update online players

  1. Changes
    - Recreate action_train function to ensure correct column names (gold_delta, not gold_change)
    - Update get_online_players to include donor_tier for displaying donor emblems
  
  2. Notes
    - This ensures the database has the latest version with correct column references
    - Online players will now show donor emblems next to usernames
*/

-- Drop and recreate action_train to ensure correct column names
DROP FUNCTION IF EXISTS action_train(uuid, text);

CREATE FUNCTION action_train(p_player_id uuid, p_stat_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_gold_cost integer;
  v_result_text text;
  v_log_id uuid;
  v_upkeep_msg text;
BEGIN
  -- Validate stat type
  IF p_stat_type NOT IN ('attack', 'defense') THEN
    RAISE EXCEPTION 'Invalid stat type: %', p_stat_type;
  END IF;

  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;

  -- Calculate cost
  v_gold_cost := 25 + (5 * v_player.level);

  -- Validate resources
  IF v_player.turns < 3 THEN
    RAISE EXCEPTION 'Insufficient turns (need 3, have %)', v_player.turns;
  END IF;
  IF v_player.gold < v_gold_cost THEN
    RAISE EXCEPTION 'Insufficient gold (need %, have %)', v_gold_cost, v_player.gold;
  END IF;
  IF v_player.food < 1 THEN
    RAISE EXCEPTION 'Insufficient food (need 1, have %)', v_player.food;
  END IF;

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 3,
    gold = gold - v_gold_cost,
    food = food - 1,
    attack = CASE WHEN p_stat_type = 'attack' THEN attack + 1 ELSE attack END,
    defense = CASE WHEN p_stat_type = 'defense' THEN defense + 1 ELSE defense END
  WHERE id = p_player_id;

  v_result_text := format(
    'You trained intensively and increased your %s by 1!%sCost: %s gold, 1 food, 3 turns',
    p_stat_type,
    E'\n\n',
    v_gold_cost
  );

  -- Log action (using correct column names: gold_delta, not gold_change)
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    gold_delta, food_delta,
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'train', 3,
    -v_gold_cost, -1,
    v_result_text, format('Trained %s', p_stat_type), true
  ) RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id
  );
END;
$$;

-- Drop and recreate get_online_players to include donor_tier
DROP FUNCTION IF EXISTS get_online_players();

CREATE FUNCTION get_online_players()
RETURNS TABLE (
  player_id uuid,
  username text,
  faction text,
  clan_name text,
  donor_tier text,
  last_activity timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id,
    p.username,
    p.faction,
    c.name as clan_name,
    COALESCE(p.donor_tier, 'NONE') as donor_tier,
    pr.last_activity
  FROM players p
  LEFT JOIN clan_members cm ON cm.player_id = p.id
  LEFT JOIN clans c ON c.id = cm.clan_id
  LEFT JOIN player_presence pr ON pr.player_id = p.id
  WHERE pr.last_activity > NOW() - INTERVAL '10 minutes'
  ORDER BY pr.last_activity DESC;
END;
$$;

GRANT EXECUTE ON FUNCTION action_train(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION get_online_players() TO authenticated;
