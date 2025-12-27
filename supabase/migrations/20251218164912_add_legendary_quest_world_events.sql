/*
  # Add Legendary Quest World Events

  ## Overview
  Automatically creates world events whenever a player triggers a legendary quest.
  This celebrates the rare achievement and makes it visible to all players.

  ## Changes
  1. Updates `action_quest` function to insert world events for legendary quests
  2. Uses event_type 'legendary_quest_success' or 'legendary_quest_fail'
  3. Includes player name and quest name in the public announcement

  ## Event Types
  - `legendary_quest_success` - Player successfully completed a legendary quest
  - `legendary_quest_fail` - Player attempted a legendary quest but failed

  ## Security
  - No RLS changes needed
  - World events already visible to all authenticated users
  - Events created automatically by system functions
*/

-- Update action_quest function to create world events for legendary quests
CREATE OR REPLACE FUNCTION action_quest(player_uuid UUID)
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
  v_success_rate NUMERIC;
  v_base_success_rate NUMERIC;
  v_attack_modifier NUMERIC;
  v_avg_attack NUMERIC;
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
  v_health_result record;
  v_is_legendary BOOLEAN := FALSE;
  v_legendary_multiplier NUMERIC;
  v_world_event_text TEXT;
BEGIN
  -- Apply health regen/revival
  SELECT * INTO v_health_result FROM apply_health_regen_and_revival(player_uuid);

  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration (legacy)
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);

  -- BLOCK if incapacitated
  IF v_player.is_incapacitated THEN
    RETURN json_build_object('error', format('You are incapacitated and must rest. You will recover at %s.',
      TO_CHAR(v_player.incapacitated_until, 'YYYY-MM-DD HH24:MI:SS')));
  END IF;

  -- Check turns
  IF v_player.turns < 5 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 5 turns.');
  END IF;

  -- Check for legendary quest roll (0.05% chance = 0.0005)
  IF random() < 0.0005 THEN
    v_is_legendary := TRUE;
    v_legendary_multiplier := 3.0 + (random() * 2.0); -- 3-5x multiplier

    -- Select a legendary quest (weight = 0)
    SELECT * INTO v_quest
    FROM quests
    WHERE min_level <= v_player.level AND weight = 0
    ORDER BY random()
    LIMIT 1;

    -- If no legendary quest found, fall through to normal quests
    IF v_quest IS NULL THEN
      v_is_legendary := FALSE;
    END IF;
  END IF;

  -- If not legendary, select normal quest
  IF NOT v_is_legendary THEN
    -- Get available quests (exclude legendary ones with weight = 0)
    SELECT SUM(weight) INTO v_total_weight
    FROM quests
    WHERE min_level <= v_player.level AND weight > 0;

    IF v_total_weight IS NULL OR v_total_weight = 0 THEN
      RETURN json_build_object('error', 'No available quests');
    END IF;

    -- Weighted random selection
    v_random_value := random() * v_total_weight;

    SELECT * INTO v_quest
    FROM (
      SELECT *, SUM(weight) OVER (ORDER BY id) as cumulative_weight
      FROM quests
      WHERE min_level <= v_player.level AND weight > 0
    ) q
    WHERE cumulative_weight >= v_random_value
    ORDER BY cumulative_weight
    LIMIT 1;
  END IF;

  -- Calculate average attack across all players
  SELECT AVG(attack) INTO v_avg_attack FROM players;

  -- Calculate attack modifier (-10% to +10% based on player vs average)
  -- If player attack is 50% higher than average, get +10% bonus
  -- If player attack is 50% lower than average, get -10% penalty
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
    -- SUCCESS
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_gold_gained := FLOOR(v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min)));

    -- Apply legendary multiplier
    IF v_is_legendary THEN
      v_xp_gained := FLOOR(v_xp_gained * v_legendary_multiplier);
      v_gold_gained := FLOOR(v_gold_gained * v_legendary_multiplier);
    END IF;

    -- Narrative success format
    IF v_is_legendary THEN
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n✨ LEGENDARY QUEST ✨\n%s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n🌟 %s\n\n💎 LEGENDARY REWARDS:\n   • %s XP (%.1fx multiplier!)\n   • %s Gold (%.1fx multiplier!)',
        v_quest.name,
        v_quest.description,
        v_quest.success_text,
        v_xp_gained,
        v_legendary_multiplier,
        v_gold_gained,
        v_legendary_multiplier
      );

      -- Create world event for legendary quest success
      v_world_event_text := format(
        '✨ LEGENDARY ACHIEVEMENT! ✨ %s has successfully completed %s, one of the rarest challenges in the realm! The gods themselves take notice of this incredible feat.',
        v_player.username,
        v_quest.name
      );

      INSERT INTO world_events (event_type, public_text, related_player_id)
      VALUES ('legendary_quest_success', v_world_event_text, player_uuid);
    ELSE
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n📜 %s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n✨ %s\n\n💰 Rewards Earned:\n   • %s XP\n   • %s Gold',
        v_quest.name,
        v_quest.description,
        v_quest.success_text,
        v_xp_gained,
        v_gold_gained
      );
    END IF;
  ELSE
    -- FAILURE - narrative, not clinical
    v_health_lost := FLOOR(1 + (random() * 3))::INTEGER;

    -- Legendary quest failures hurt more
    IF v_is_legendary THEN
      v_health_lost := v_health_lost * 2;
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n⚡ LEGENDARY QUEST ⚡\n%s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n💔 %s\n\nThe legendary challenge proves too much. You stagger away, having lost %s health in the brutal ordeal.',
        v_quest.name,
        v_quest.description,
        v_quest.failure_text,
        v_health_lost
      );

      -- Create world event for legendary quest attempt (even on failure, it's noteworthy)
      v_world_event_text := format(
        '⚡ LEGENDARY CHALLENGE! ⚡ %s has encountered %s, one of the rarest trials in existence! Though they did not succeed, their courage in facing such a challenge is recognized across the realm.',
        v_player.username,
        v_quest.name
      );

      INSERT INTO world_events (event_type, public_text, related_player_id)
      VALUES ('legendary_quest_fail', v_world_event_text, player_uuid);
    ELSE
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n📜 %s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n💔 %s\n\nYou nurse your wounds, having lost %s health in the ordeal.',
        v_quest.name,
        v_quest.description,
        v_quest.failure_text,
        v_health_lost
      );
    END IF;
  END IF;

  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;

  IF v_levels_gained > 0 THEN
    v_result_text := v_result_text || format(E'\n\n🎉 LEVEL UP! You are now level %s!', v_new_level);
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
    PERFORM trigger_incapacitation(
      player_uuid,
      format('%s has been incapacitated during a perilous quest. They lie wounded and require time to recover.', v_player.username)
    );

    v_result_text := v_result_text || format(
      E'\n\n⚠️ INCAPACITATED\nYour injuries are too severe. You slip into unconsciousness and will need time to recover.\nRecovery time: %s',
      TO_CHAR(now() + INTERVAL '6 hours', 'YYYY-MM-DD HH24:MI:SS')
    );
  END IF;

  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'quest',
    v_result_text,
    json_build_object('xp', v_xp_gained, 'gold', v_gold_gained, 'levelsGained', v_levels_gained, 'legendary', v_is_legendary)::jsonb,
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
      'newLevel', v_new_level,
      'legendary', v_is_legendary,
      'successRate', ROUND(v_success_rate * 100, 1),
      'attackModifier', ROUND(v_attack_modifier * 100, 1)
    )
  );
END;
$$;

GRANT EXECUTE ON FUNCTION action_quest(uuid) TO authenticated;