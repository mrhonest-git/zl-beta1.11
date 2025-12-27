/*
  # Add Work Scenarios System

  1. Changes
    - Add variety to work action with multiple scenario narratives
    - Work scenarios describe different types of labor
    - Each scenario provides contextual flavor text
    - Gold earned still calculated dynamically based on level

  2. Security
    - No RLS changes needed
*/

CREATE OR REPLACE FUNCTION action_work(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_gold_earned integer;
  v_result_text text;
  v_log_id uuid;
  v_upkeep_msg text;
  v_god_bonus numeric := 1.0;
  v_base_gold numeric;
  v_scenario_num integer;
  v_scenario_text text;
BEGIN
  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_player_id);
  v_upkeep_msg := apply_daily_upkeep(p_player_id);

  -- Get player state
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;

  -- Validate turns
  IF v_player.turns < 1 THEN
    RAISE EXCEPTION 'Insufficient turns (need 1, have %)', v_player.turns;
  END IF;

  -- Apply god bonus
  v_god_bonus := CASE v_player.faction
    WHEN 'Zeus' THEN 1.15
    WHEN 'Poseidon' THEN 1.0
    WHEN 'Hades' THEN 1.0
    ELSE 1.0
  END;

  -- Calculate gold: Base + level scaling, with 0.9-1.3 random variance
  v_base_gold := (20 + (v_player.level * 5)) * (0.9 + (RANDOM() * 0.4));
  v_gold_earned := FLOOR(v_base_gold * v_god_bonus);

  -- Select random work scenario (1-15)
  v_scenario_num := FLOOR(RANDOM() * 15) + 1;

  -- Generate scenario text
  v_scenario_text := CASE v_scenario_num
    WHEN 1 THEN 'You spend the day hauling lumber at the shipyard. The work is backbreaking, splinters dig into your hands, but the foreman pays fairly for honest labor.'
    WHEN 2 THEN 'You assist the blacksmith, pumping the bellows and organizing tools. The heat is intense, but the smith appreciates your help and tips generously.'
    WHEN 3 THEN 'You take a shift at the docks, loading and unloading cargo ships. The work is grueling, but sailors tip well for careful handling of their goods.'
    WHEN 4 THEN 'You work the fields, harvesting crops under the hot sun. It''s exhausting work, but there''s satisfaction in seeing the wagon fill with grain.'
    WHEN 5 THEN 'You help repair the town walls, mixing mortar and hauling stones. The masons appreciate an extra pair of strong hands.'
    WHEN 6 THEN 'You work at the stables, mucking stalls and grooming horses. It''s not glamorous, but the stable master pays promptly and the horses are pleasant company.'
    WHEN 7 THEN 'You assist a merchant, carrying goods to market and helping customers. Your charm and strong back earn you a good day''s wages.'
    WHEN 8 THEN 'You spend the day fishing at the docks. Your catch is decent, and you sell the fresh fish at market for a fair price.'
    WHEN 9 THEN 'You work as a guard for a merchant caravan passing through town. Nothing eventful happens, and you''re paid for a safe, boring day.'
    WHEN 10 THEN 'You help the baker through the busy morning rush. The work is hot and hectic, but you leave with wages and fresh bread.'
    WHEN 11 THEN 'You work at the quarry, breaking rocks and hauling stone. Your muscles ache, but the pay matches the effort.'
    WHEN 12 THEN 'You assist the herbalist, gathering plants from the forest. Your knowledge of the wilderness earns you bonus pay for finding rare specimens.'
    WHEN 13 THEN 'You work at the tavern serving drinks and breaking up minor disputes. Tips from grateful patrons supplement your wages nicely.'
    WHEN 14 THEN 'You help the carpenter, sawing lumber and assembling furniture. The craftsman appreciates your precision and pays accordingly.'
    ELSE 'You work odd jobs around town—running errands, making deliveries, helping wherever needed. The variety keeps it interesting, and the coin adds up.'
  END;

  -- Apply changes
  UPDATE players
  SET
    turns = turns - 1,
    gold = gold + v_gold_earned
  WHERE id = p_player_id;

  v_result_text := format(
    '%s You earned %s gold.%s',
    v_scenario_text,
    v_gold_earned,
    CASE WHEN v_player.faction = 'Zeus' THEN E'\n\nZeus'' blessing grants bonus gold!' ELSE '' END
  );

  -- Log action
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, gold_delta,
    result_text, success
  )
  VALUES (
    p_player_id,
    'work',
    1,
    v_gold_earned,
    v_result_text,
    true
  )
  RETURNING id INTO v_log_id;

  -- Return result
  SELECT * INTO v_player FROM players WHERE id = p_player_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', v_result_text,
    'gold_earned', v_gold_earned,
    'player', jsonb_build_object(
      'gold', v_player.gold,
      'turns', v_player.turns,
      'health', v_player.health,
      'max_health', v_player.max_health
    )
  );
END;
$$;
