/*
  # Balance Work Action Rewards

  1. Changes
    - Increase work gold rewards to be competitive with questing
    - Work now gives: (20 + level * 5) * (0.9 to 1.3 random multiplier)
    - This makes work give more gold per turn than questing, but no XP
    - Trade-off: Work is better for pure gold farming, Quest is better for XP + gold
    
  2. Balance Analysis
    - Quest: 5 turns, ~25 gold average + ~30 XP average at low levels = ~5 gold + 6 XP per turn
    - Work (NEW): 1 turn, ~22-36 gold at level 1, ~33-57 gold at level 5, ~44-78 gold at level 10
    - Work gives 4-5x more gold per turn than questing, but 0 XP
    - Players choose: XP progression (quest) vs pure gold farming (work)

  3. Security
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
  -- This makes work significantly better for gold than questing
  v_base_gold := (20 + (v_player.level * 5)) * (0.9 + (RANDOM() * 0.4));
  v_gold_earned := FLOOR(v_base_gold * v_god_bonus);

  -- Apply changes
  UPDATE players
  SET 
    turns = turns - 1,
    gold = gold + v_gold_earned
  WHERE id = p_player_id;

  v_result_text := format(
    'You worked hard and earned %s gold.%s',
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
