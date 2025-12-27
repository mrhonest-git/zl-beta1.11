/*
  # Fix PvP Combat Message Clarity

  ## Overview
  Updates the PvP battle messages to clearly show base stats and calculated combat power,
  making the results easier to understand.

  ## Changes
  - Victory message now shows: "base attack vs base defense, rolled X vs Y total power"
  - Defeat message now shows: "base attack vs base defense, rolled X vs Y total power"
  - Makes it clear how the final combat calculation worked

  ## Security
  - No security changes
*/

DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

CREATE FUNCTION action_pvp_attack(p_attacker_id UUID, p_defender_id UUID)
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
  v_level_diff INTEGER;
  v_reward_multiplier NUMERIC := 1.0;
  v_risk_multiplier NUMERIC := 1.0;
  v_gold_percent NUMERIC;
  v_resource_percent NUMERIC;
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_xp_gained INTEGER := 0;
  v_fame_gained INTEGER := 0;
  v_attacker_health_lost INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_level_context TEXT := '';
  v_impact_level TEXT := 'minor';
  v_log_id UUID;
  v_battle_log_id UUID;
  v_final_health INTEGER;
  v_total_value_stolen INTEGER := 0;
  v_is_legendary BOOLEAN := false;
BEGIN
  IF p_attacker_id = p_defender_id THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;

  SELECT * INTO v_player FROM apply_turn_regen(p_attacker_id);

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  SELECT * INTO v_player FROM apply_health_regen(p_attacker_id);

  IF v_player.turns < 6 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 6 turns.');
  END IF;

  SELECT * INTO v_target FROM players WHERE id = p_defender_id;

  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;

  IF v_target.level < 5 THEN
    RETURN json_build_object('error', 'This player is under level 5 and cannot be attacked.');
  END IF;

  IF v_target.protected_until IS NOT NULL AND v_target.protected_until > NOW() THEN
    RETURN json_build_object(
      'error',
      format('This player is under temporary protection until %s',
        to_char(v_target.protected_until, 'YYYY-MM-DD HH24:MI:SS'))
    );
  END IF;

  v_level_diff := v_target.level - v_player.level;

  IF v_level_diff <= -5 THEN
    v_reward_multiplier := 0.2;
    v_level_context := ' (weak target)';
  ELSIF v_level_diff = -4 OR v_level_diff = -3 THEN
    v_reward_multiplier := 0.4;
    v_level_context := ' (below your level)';
  ELSIF v_level_diff = -2 OR v_level_diff = -1 THEN
    v_reward_multiplier := 0.7;
    v_level_context := ' (slightly weaker)';
  ELSIF v_level_diff = 0 THEN
    v_reward_multiplier := 1.0;
    v_level_context := ' (equal opponent)';
  ELSIF v_level_diff = 1 OR v_level_diff = 2 THEN
    v_reward_multiplier := 1.3;
    v_level_context := ' (challenging foe)';
  ELSIF v_level_diff = 3 OR v_level_diff = 4 THEN
    v_reward_multiplier := 1.6;
    v_level_context := ' (formidable opponent)';
    v_is_legendary := true;
  ELSE
    v_reward_multiplier := 2.0;
    v_level_context := ' (LEGENDARY challenge)';
    v_is_legendary := true;
  END IF;

  v_gold_percent := LEAST(0.30, 0.10 + (v_player.level * 0.005));
  v_resource_percent := LEAST(0.15, 0.05 + (v_player.level * 0.0025));

  IF v_player.level >= 21 THEN
    v_impact_level := 'major';
  ELSIF v_player.level >= 11 THEN
    v_impact_level := 'notable';
  ELSIF v_player.level >= 6 THEN
    v_impact_level := 'minor';
  ELSE
    v_impact_level := 'skirmish';
  END IF;

  IF v_level_diff <= -3 THEN
    v_risk_multiplier := 0.5;
  ELSIF v_level_diff >= 3 THEN
    v_risk_multiplier := 1.5;
  ELSE
    v_risk_multiplier := 1.0;
  END IF;

  IF v_player.last_attacked_by = p_defender_id
     AND v_player.last_attacked_at IS NOT NULL
     AND (NOW() - v_player.last_attacked_at) < INTERVAL '2 hours' THEN
    v_is_retaliation := true;
    v_retaliation_bonus := 0.10;
  END IF;

  v_battle_seed := p_attacker_id::TEXT || '-' || p_defender_id::TEXT || '-' || extract(epoch from now())::TEXT;

  v_base_attacker_power := v_player.attack + FLOOR(v_player.level * 0.5) + FLOOR(seeded_random(v_battle_seed) * 20);
  v_attacker_power := FLOOR(v_base_attacker_power * (1 + v_retaliation_bonus));
  v_defender_power := v_target.defense + FLOOR(v_target.level * 0.5) + FLOOR(seeded_random(v_battle_seed || 'def') * 20);

  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN p_attacker_id ELSE p_defender_id END;

  IF v_is_victory THEN
    v_gold_stolen := FLOOR(v_target.gold * v_gold_percent * v_reward_multiplier);
    v_food_stolen := FLOOR(v_target.food * v_resource_percent * v_reward_multiplier);
    v_wood_stolen := FLOOR(v_target.wood * v_resource_percent * v_reward_multiplier);
    v_stone_stolen := FLOOR(v_target.stone * v_resource_percent * v_reward_multiplier);

    v_total_value_stolen := v_gold_stolen + (v_food_stolen * 2) + (v_wood_stolen * 3) + (v_stone_stolen * 4);

    v_xp_gained := FLOOR((20 + (v_player.level * 2) + (v_target.level * 2)) * v_reward_multiplier);

    v_fame_gained := FLOOR(((v_player.level + v_target.level) / 2.0) * v_reward_multiplier);

    IF v_is_legendary THEN
      v_fame_gained := v_fame_gained * 2;
    END IF;

    v_battle_text := format(
      '%s (Lvl %s, %s ATK) launched %s attack on %s (Lvl %s, %s DEF)%s! Combat roll: %s power vs %s power. Victory! Plundered: %s gold (%s%%), %s food, %s wood, %s stone. Gained %s XP and %s Fame!',
      v_player.username,
      v_player.level,
      v_player.attack,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username,
      v_target.level,
      v_target.defense,
      v_level_context,
      v_attacker_power,
      v_defender_power,
      v_gold_stolen,
      ROUND(v_gold_percent * 100),
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen,
      v_xp_gained,
      v_fame_gained
    );

    UPDATE players
    SET
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      xp = xp + v_xp_gained,
      fame = fame + v_fame_gained,
      total_pvp_wins = total_pvp_wins + 1,
      legendary_victories = legendary_victories + CASE WHEN v_is_legendary THEN 1 ELSE 0 END,
      most_valuable_victory = CASE
        WHEN most_valuable_victory IS NULL OR v_total_value_stolen > COALESCE((most_valuable_victory->>'value')::INTEGER, 0)
        THEN jsonb_build_object(
          'target', v_target.username,
          'target_level', v_target.level,
          'value', v_total_value_stolen,
          'date', NOW()
        )
        ELSE most_valuable_victory
      END,
      turns = turns - 6,
      updated_at = NOW()
    WHERE id = p_attacker_id;

    UPDATE players
    SET
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      total_pvp_losses = total_pvp_losses + 1,
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_defender_id;

    INSERT INTO pvp_fame_log (player_id, fame_delta, reason, context)
    VALUES (
      p_attacker_id,
      v_fame_gained,
      format('Victory against %s (Lvl %s)', v_target.username, v_target.level),
      jsonb_build_object(
        'target', v_target.username,
        'target_level', v_target.level,
        'level_diff', v_level_diff,
        'legendary', v_is_legendary,
        'loot_value', v_total_value_stolen
      )
    );

    IF v_player.clan_id IS NOT NULL THEN
      INSERT INTO clan_pvp_contributions (
        clan_id, player_id, contribution_type,
        fame_earned, gold_secured, details
      ) VALUES (
        v_player.clan_id,
        p_attacker_id,
        CASE WHEN v_is_legendary THEN 'legendary_win' ELSE 'victory' END,
        v_fame_gained,
        v_gold_stolen,
        jsonb_build_object(
          'target', v_target.username,
          'target_level', v_target.level,
          'impact_level', v_impact_level
        )
      );
    END IF;

    IF v_impact_level = 'major' OR (v_impact_level = 'notable' AND v_is_legendary) THEN
      PERFORM write_world_event(
        CASE
          WHEN v_is_legendary THEN 'legendary_pvp_victory'
          ELSE 'major_pvp_victory'
        END,
        format('%s (Lvl %s) has %s in a %s battle, plundering %s gold from %s (Lvl %s)! The realm takes notice.',
          v_player.username,
          v_player.level,
          CASE WHEN v_is_legendary THEN 'achieved a LEGENDARY victory' ELSE 'emerged victorious' END,
          v_impact_level,
          v_gold_stolen,
          v_target.username,
          v_target.level
        ),
        p_attacker_id,
        jsonb_build_object(
          'attacker', v_player.username,
          'attacker_level', v_player.level,
          'defender', v_target.username,
          'defender_level', v_target.level,
          'gold_stolen', v_gold_stolen,
          'fame_gained', v_fame_gained,
          'impact_level', v_impact_level
        )
      );
    ELSIF v_impact_level = 'notable' THEN
      PERFORM write_world_event(
        'notable_pvp_victory',
        format('%s (Lvl %s) defeated %s (Lvl %s) in combat, seizing %s gold.',
          v_player.username,
          v_player.level,
          v_target.username,
          v_target.level,
          v_gold_stolen
        ),
        p_attacker_id,
        jsonb_build_object('attacker', v_player.username, 'defender', v_target.username, 'gold_stolen', v_gold_stolen)
      );
    END IF;

  ELSE
    IF v_risk_multiplier = 0.5 THEN
      v_attacker_health_lost := FLOOR(1 + (random() * 1))::INTEGER;
    ELSIF v_risk_multiplier = 1.5 THEN
      v_attacker_health_lost := FLOOR(4 + (random() * 2))::INTEGER;
    ELSE
      v_attacker_health_lost := FLOOR(2 + (random() * 2))::INTEGER;
    END IF;

    v_fame_gained := -FLOOR(v_player.level * 0.5);

    v_battle_text := format(
      '%s (Lvl %s, %s ATK) attacked %s (Lvl %s, %s DEF)%s, but the defenses held strong! Combat roll: %s power vs %s power. %s retreated wounded, losing %s health and %s fame.',
      v_player.username,
      v_player.level,
      v_player.attack,
      v_target.username,
      v_target.level,
      v_target.defense,
      v_level_context,
      v_attacker_power,
      v_defender_power,
      v_player.username,
      v_attacker_health_lost,
      ABS(v_fame_gained)
    );

    v_final_health := GREATEST(0, v_player.health - v_attacker_health_lost);

    UPDATE players
    SET
      turns = turns - 6,
      health = v_final_health,
      fame = GREATEST(0, fame + v_fame_gained),
      total_pvp_losses = total_pvp_losses + 1,
      updated_at = NOW()
    WHERE id = p_attacker_id;

    INSERT INTO pvp_fame_log (player_id, fame_delta, reason, context)
    VALUES (
      p_attacker_id,
      v_fame_gained,
      format('Defeat by %s (Lvl %s)', v_target.username, v_target.level),
      jsonb_build_object(
        'target', v_target.username,
        'target_level', v_target.level,
        'health_lost', v_attacker_health_lost
      )
    );

    IF v_final_health = 0 THEN
      v_battle_text := v_battle_text || format(' %s was grievously wounded and collapsed unconscious.', v_player.username);

      IF v_impact_level IN ('major', 'notable') THEN
        PERFORM write_world_event(
          'player_incapacitated',
          format('%s (Lvl %s) has been incapacitated in a failed attack against %s (Lvl %s). A %s warrior lies wounded.',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level,
            v_impact_level
          ),
          p_attacker_id,
          jsonb_build_object(
            'attacker', v_player.username,
            'attacker_level', v_player.level,
            'defender', v_target.username,
            'impact_level', v_impact_level
          )
        );
      END IF;
    END IF;

    UPDATE players
    SET
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_defender_id;

    IF v_target.clan_id IS NOT NULL AND v_impact_level IN ('major', 'notable') THEN
      INSERT INTO clan_pvp_contributions (
        clan_id, player_id, contribution_type,
        fame_earned, gold_secured, details
      ) VALUES (
        v_target.clan_id,
        p_defender_id,
        'defense',
        FLOOR(v_target.level * 0.5),
        0,
        jsonb_build_object(
          'attacker', v_player.username,
          'attacker_level', v_player.level,
          'impact_level', v_impact_level
        )
      );
    END IF;
  END IF;

  INSERT INTO battle_logs (
    attacker_id, defender_id,
    attacker_username, defender_username,
    winner_id, attacker_power, defender_power,
    gold_stolen, food_stolen, wood_stolen, stone_stolen,
    battle_seed, battle_text
  ) VALUES (
    p_attacker_id, p_defender_id,
    v_player.username, v_target.username,
    v_winner_id, v_attacker_power, v_defender_power,
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
    v_battle_seed, v_battle_text
  ) RETURNING id INTO v_battle_log_id;

  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, xp_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_attacker_id, 'pvp_attack', 6,
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen, v_xp_gained, -v_attacker_health_lost,
    v_battle_text,
    format('Lvl %s → Lvl %s (Diff: %s) | Impact: %s | Fame: %s | Loot%%: %s | Victory: %s',
      v_player.level, v_target.level, v_level_diff, v_impact_level,
      v_fame_gained, ROUND(v_gold_percent * 100), v_is_victory
    ),
    v_is_victory
  ) RETURNING id INTO v_log_id;

  SELECT * INTO v_player FROM players WHERE id = p_attacker_id;

  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_battle_text,
    'logId', v_log_id,
    'battle', json_build_object(
      'victory', v_is_victory,
      'attackerPower', v_attacker_power,
      'defenderPower', v_defender_power,
      'healthLost', v_attacker_health_lost,
      'xpGained', v_xp_gained,
      'fameGained', v_fame_gained,
      'levelDifference', v_level_diff,
      'rewardMultiplier', v_reward_multiplier,
      'lootPercent', v_gold_percent,
      'impactLevel', v_impact_level,
      'legendary', v_is_legendary,
      'battleLogId', v_battle_log_id,
      'spoils', json_build_object(
        'gold', v_gold_stolen,
        'food', v_food_stolen,
        'wood', v_wood_stolen,
        'stone', v_stone_stolen,
        'totalValue', v_total_value_stolen
      )
    )
  );
END;
$$;

GRANT EXECUTE ON FUNCTION action_pvp_attack(uuid, uuid) TO authenticated;
