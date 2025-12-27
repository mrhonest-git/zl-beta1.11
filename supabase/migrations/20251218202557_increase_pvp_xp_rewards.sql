/*
  # Increase PvP XP Rewards

  ## Overview
  Updates the PvP attack function to award significantly more XP,
  making it competitive with quest rewards and more rewarding for players
  who engage in PvP combat.

  ## Changes
  - Increases base XP formula from 20 + (level * 2) + (target_level * 2)
    to 40 + (level * 4) + (target_level * 4)
  - Makes PvP XP rewards comparable to quest XP rewards
  - Equal level fights now award ~120 XP (was ~60 XP)
  - Challenging fights (+1-2 levels) award ~156 XP (was ~78 XP)
  - Formidable fights (+3-4 levels) award ~192 XP (was ~96 XP)
  - Legendary fights (+5+ levels) award ~240 XP (was ~120 XP)

  ## Example Comparison (Level 10 vs Level 10)
  - Old: 60 XP
  - New: 120 XP
  - Medium Quest Average: 72 XP
  - Hard Quest Average: 155 XP
  - This makes PvP competitive with hard quests

  ## Security
  - No security changes, maintains existing RLS policies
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
  v_attacker_protection record;
  v_defender_protection record;
  v_protection_modifier NUMERIC := 1.0;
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

  SELECT * INTO v_attacker_protection
  FROM get_protection_status(p_attacker_id);

  IF v_attacker_protection.is_protected THEN
    RETURN json_build_object(
      'error',
      'You are under New Player Protection and cannot attack other players. Protection ends when you reach Level 5 or after 72 hours.'
    );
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

  SELECT * INTO v_defender_protection
  FROM get_protection_status(p_defender_id);

  IF v_defender_protection.is_protected THEN
    v_protection_modifier := 0.2;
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
    v_gold_stolen := FLOOR(v_target.gold * v_gold_percent * v_reward_multiplier * v_protection_modifier);
    v_food_stolen := FLOOR(v_target.food * v_resource_percent * v_reward_multiplier * v_protection_modifier);
    v_wood_stolen := FLOOR(v_target.wood * v_resource_percent * v_reward_multiplier * v_protection_modifier);
    v_stone_stolen := FLOOR(v_target.stone * v_resource_percent * v_reward_multiplier * v_protection_modifier);

    v_total_value_stolen := v_gold_stolen + (v_food_stolen * 2) + (v_wood_stolen * 3) + (v_stone_stolen * 4);

    -- NEW XP FORMULA: Doubled base and doubled level contribution (40 + level*4 + target_level*4)
    v_xp_gained := FLOOR((40 + (v_player.level * 4) + (v_target.level * 4)) * v_reward_multiplier * v_protection_modifier);

    v_battle_text := format(
      E'🗡️  COMBAT SCENARIO\n%s (Level %s) launched %s attack on %s (Level %s)%s%s\n\n' ||
      E'⚔️  BATTLE BREAKDOWN\n' ||
      E'Attacker: %s ATK + %s (level) + %s (roll) %s = %s Combat Power\n' ||
      E'Defender: %s DEF + %s (level) + %s (roll) = %s Combat Power\n\n' ||
      E'✅  VICTORY!\n' ||
      E'%s overwhelmed the defenses and claimed victory!\n\n' ||
      E'💰  SPOILS OF WAR\n' ||
      E'Gold: +%s (%s%% of target''s %s)\n' ||
      E'Food: +%s\n' ||
      E'Wood: +%s\n' ||
      E'Stone: +%s\n' ||
      E'XP: +%s',
      v_player.username,
      v_player.level,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username,
      v_target.level,
      v_level_context,
      CASE WHEN v_defender_protection.is_protected THEN ' [PROTECTED]' ELSE '' END,
      v_player.attack,
      FLOOR(v_player.level * 0.5),
      FLOOR(seeded_random(v_battle_seed) * 20),
      CASE WHEN v_is_retaliation THEN '(+10% revenge bonus) ' ELSE '' END,
      v_attacker_power,
      v_target.defense,
      FLOOR(v_target.level * 0.5),
      FLOOR(seeded_random(v_battle_seed || 'def') * 20),
      v_defender_power,
      v_player.username,
      v_gold_stolen,
      ROUND(v_gold_percent * 100),
      v_target.gold,
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen,
      v_xp_gained
    );

    UPDATE players
    SET
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      xp = xp + v_xp_gained,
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

    -- Log ALL victories to world events (not just major/notable)
    IF NOT v_defender_protection.is_protected THEN
      IF v_is_legendary THEN
        -- Legendary victories get special treatment
        PERFORM write_world_event(
          'legendary_pvp_victory',
          format('%s (Lvl %s) achieved a LEGENDARY victory against %s (Lvl %s), plundering %s gold!',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level,
            v_gold_stolen
          ),
          p_attacker_id,
          NULL
        );
      ELSIF v_impact_level = 'major' THEN
        -- Major battles
        PERFORM write_world_event(
          'major_pvp_victory',
          format('%s (Lvl %s) crushed %s (Lvl %s) in a major battle, seizing %s gold.',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level,
            v_gold_stolen
          ),
          p_attacker_id,
          NULL
        );
      ELSIF v_impact_level = 'notable' THEN
        -- Notable battles
        PERFORM write_world_event(
          'notable_pvp_victory',
          format('%s (Lvl %s) defeated %s (Lvl %s), claiming %s gold.',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level,
            v_gold_stolen
          ),
          p_attacker_id,
          NULL
        );
      ELSE
        -- All other victories (minor/skirmish)
        PERFORM write_world_event(
          'pvp_victory',
          format('%s (Lvl %s) defeated %s (Lvl %s) in combat.',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level
          ),
          p_attacker_id,
          NULL
        );
      END IF;
    END IF;

  ELSE
    IF v_risk_multiplier = 0.5 THEN
      v_attacker_health_lost := FLOOR(1 + (random() * 1))::INTEGER;
    ELSIF v_risk_multiplier = 1.5 THEN
      v_attacker_health_lost := FLOOR(4 + (random() * 2))::INTEGER;
    ELSE
      v_attacker_health_lost := FLOOR(2 + (random() * 2))::INTEGER;
    END IF;

    v_battle_text := format(
      E'🗡️  COMBAT SCENARIO\n%s (Level %s) attacked %s (Level %s)%s%s\n\n' ||
      E'⚔️  BATTLE BREAKDOWN\n' ||
      E'Attacker: %s ATK + %s (level) + %s (roll) %s = %s Combat Power\n' ||
      E'Defender: %s DEF + %s (level) + %s (roll) = %s Combat Power\n\n' ||
      E'❌  DEFEAT!\n' ||
      E'The defenses held strong! %s was repelled.\n\n' ||
      E'💔  CASUALTIES\n' ||
      E'Health Lost: -%s HP\n' ||
      E'No resources stolen',
      v_player.username,
      v_player.level,
      v_target.username,
      v_target.level,
      v_level_context,
      CASE WHEN v_defender_protection.is_protected THEN ' [PROTECTED]' ELSE '' END,
      v_player.attack,
      FLOOR(v_player.level * 0.5),
      FLOOR(seeded_random(v_battle_seed) * 20),
      CASE WHEN v_is_retaliation THEN '(+10% revenge bonus) ' ELSE '' END,
      v_attacker_power,
      v_target.defense,
      FLOOR(v_target.level * 0.5),
      FLOOR(seeded_random(v_battle_seed || 'def') * 20),
      v_defender_power,
      v_player.username,
      v_attacker_health_lost
    );

    v_final_health := GREATEST(0, v_player.health - v_attacker_health_lost);

    UPDATE players
    SET
      turns = turns - 6,
      health = v_final_health,
      total_pvp_losses = total_pvp_losses + 1,
      updated_at = NOW()
    WHERE id = p_attacker_id;

    IF v_final_health = 0 THEN
      v_battle_text := v_battle_text || format(E'\n\n⚰️  INCAPACITATED!\n%s collapsed unconscious from their wounds.', v_player.username);

      -- Log incapacitation to world events
      IF NOT v_defender_protection.is_protected THEN
        PERFORM write_world_event(
          'player_incapacitated',
          format('%s (Lvl %s) was incapacitated in a failed attack against %s (Lvl %s).',
            v_player.username,
            v_player.level,
            v_target.username,
            v_target.level
          ),
          p_attacker_id,
          NULL
        );
      END IF;
    END IF;

    UPDATE players
    SET
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_defender_id;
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
    format('Lvl %s → Lvl %s (Diff: %s) | Impact: %s | Loot%%: %s | Victory: %s | Protected: %s',
      v_player.level, v_target.level, v_level_diff, v_impact_level,
      ROUND(v_gold_percent * 100), v_is_victory, v_defender_protection.is_protected
    ),
    v_is_victory
  ) RETURNING id INTO v_log_id;

  PERFORM check_and_log_protection_end(p_attacker_id);
  PERFORM check_and_log_protection_end(p_defender_id);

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
      'levelDifference', v_level_diff,
      'rewardMultiplier', v_reward_multiplier,
      'lootPercent', v_gold_percent,
      'impactLevel', v_impact_level,
      'legendary', v_is_legendary,
      'battleLogId', v_battle_log_id,
      'defenderProtected', v_defender_protection.is_protected,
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
