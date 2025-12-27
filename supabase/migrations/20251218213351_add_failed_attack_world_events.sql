/*
  # Add Failed Attack World Events

  1. Changes
    - Log ALL failed PvP attacks (attacker loses) to world events
    - Previously only logged successful attacks and incapacitations
    - Now failed attacks where attacker survives are also logged
    - Different event types based on impact level (defender level)

  2. World Event Types
    - `pvp_defense_major` - Defender level 21+
    - `pvp_defense_notable` - Defender level 11-20
    - `pvp_defense` - Defender level 6-10
    - `pvp_defense_minor` - Defender level 1-5

  3. Security
    - No security changes needed
*/

CREATE OR REPLACE FUNCTION action_pvp_attack(p_attacker_id UUID, p_defender_id UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_target players;
  v_attacker_clan_id uuid;
  v_defender_clan_id uuid;
  v_reputation_gained integer := 0;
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
  v_damage_multiplier NUMERIC := 1.0;
  v_gold_percent NUMERIC;
  v_resource_percent NUMERIC;
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_xp_gained INTEGER := 0;
  v_attacker_health_lost INTEGER := 0;
  v_defender_health_lost INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_level_context TEXT := '';
  v_impact_level TEXT := 'minor';
  v_log_id UUID;
  v_battle_log_id UUID;
  v_final_attacker_health INTEGER;
  v_final_defender_health INTEGER;
  v_total_value_stolen INTEGER := 0;
  v_is_legendary BOOLEAN := false;
  v_attacker_incapacitated BOOLEAN;
  v_defender_incapacitated BOOLEAN;
BEGIN
  -- Check self-attack
  IF p_attacker_id = p_defender_id THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;

  -- Check if attacker is incapacitated
  SELECT is_player_incapacitated(p_attacker_id) INTO v_attacker_incapacitated;
  IF v_attacker_incapacitated THEN
    RETURN json_build_object(
      'error',
      'You are incapacitated and cannot attack. You must recover from your wounds first.'
    );
  END IF;

  -- Check if defender is incapacitated
  SELECT is_player_incapacitated(p_defender_id) INTO v_defender_incapacitated;
  IF v_defender_incapacitated THEN
    RETURN json_build_object(
      'error',
      'This player is incapacitated and cannot be attacked. They are unconscious and recovering from their wounds.'
    );
  END IF;

  -- Check attacker protection status
  SELECT * INTO v_attacker_protection
  FROM get_protection_status(p_attacker_id);

  IF v_attacker_protection.is_protected THEN
    RETURN json_build_object(
      'error',
      'You are under New Player Protection and cannot attack other players. Protection ends when you reach Level 5 or after 72 hours.'
    );
  END IF;

  -- Clear attacker's incapacitation if they're attacking (proves recovery)
  PERFORM clear_incapacitation(p_attacker_id);

  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(p_attacker_id);

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration
  SELECT * INTO v_player FROM apply_health_regen(p_attacker_id);

  -- Check turns
  IF v_player.turns < 6 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 6 turns.');
  END IF;

  -- Get target
  SELECT * INTO v_target FROM players WHERE id = p_defender_id;

  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target player not found');
  END IF;

  -- Get clan membership for both players
  SELECT clan_id INTO v_attacker_clan_id
  FROM clan_members
  WHERE player_id = p_attacker_id;

  SELECT clan_id INTO v_defender_clan_id
  FROM clan_members
  WHERE player_id = p_defender_id;

  -- Apply reputation decay to both clans if they exist
  IF v_attacker_clan_id IS NOT NULL THEN
    PERFORM decay_clan_reputation(v_attacker_clan_id);
  END IF;

  IF v_defender_clan_id IS NOT NULL THEN
    PERFORM decay_clan_reputation(v_defender_clan_id);
  END IF;

  -- Check defender protection status
  SELECT * INTO v_defender_protection
  FROM get_protection_status(p_defender_id);

  -- If defender is protected, reduce gains/losses by 80%
  IF v_defender_protection.is_protected THEN
    v_protection_modifier := 0.2;
  END IF;

  -- Calculate level difference (positive = attacking higher level)
  v_level_diff := v_target.level - v_player.level;

  -- Calculate reward multiplier based on level difference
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
  ELSE  -- 5+
    v_reward_multiplier := 2.0;
    v_level_context := ' (LEGENDARY challenge)';
    v_is_legendary := true;
  END IF;

  -- Calculate damage multiplier based on level difference (absolute value)
  -- Higher level differences = more damage
  IF ABS(v_level_diff) >= 5 THEN
    v_damage_multiplier := 1.5;  -- 50% more damage
  ELSIF ABS(v_level_diff) >= 3 THEN
    v_damage_multiplier := 1.25;  -- 25% more damage
  ELSIF ABS(v_level_diff) >= 1 THEN
    v_damage_multiplier := 1.1;  -- 10% more damage
  ELSE
    v_damage_multiplier := 1.0;  -- Base damage
  END IF;

  -- Calculate loot percentages based on ATTACKER level (higher level = bigger stakes)
  -- Gold: 10% base + 0.5% per level (caps at 30%)
  v_gold_percent := LEAST(0.30, 0.10 + (v_player.level * 0.005));
  -- Resources: 5% base + 0.25% per level (caps at 15%)
  v_resource_percent := LEAST(0.15, 0.05 + (v_player.level * 0.0025));

  -- Determine impact level based on attacker level
  IF v_player.level >= 21 THEN
    v_impact_level := 'major';
  ELSIF v_player.level >= 11 THEN
    v_impact_level := 'notable';
  ELSIF v_player.level >= 6 THEN
    v_impact_level := 'minor';
  ELSE
    v_impact_level := 'skirmish';
  END IF;

  -- Check for retaliation window (2 hours)
  IF v_player.last_attacked_by = p_defender_id
     AND v_player.last_attacked_at IS NOT NULL
     AND (NOW() - v_player.last_attacked_at) < INTERVAL '2 hours' THEN
    v_is_retaliation := true;
    v_retaliation_bonus := 0.10;
  END IF;

  -- Generate battle seed
  v_battle_seed := p_attacker_id::TEXT || '-' || p_defender_id::TEXT || '-' || extract(epoch from now())::TEXT;

  -- Calculate combat power (level has 0.5x impact - doesn't auto-win)
  v_base_attacker_power := v_player.attack + FLOOR(v_player.level * 0.5) + FLOOR(seeded_random(v_battle_seed) * 20);
  v_attacker_power := FLOOR(v_base_attacker_power * (1 + v_retaliation_bonus));
  v_defender_power := v_target.defense + FLOOR(v_target.level * 0.5) + FLOOR(seeded_random(v_battle_seed || 'def') * 20);

  -- Determine victor (combat is skill/stat based, not level-gated)
  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN p_attacker_id ELSE p_defender_id END;

  IF v_is_victory THEN
    -- Calculate loot with level-based percentages, reward multiplier, and protection modifier
    v_gold_stolen := FLOOR(v_target.gold * v_gold_percent * v_reward_multiplier * v_protection_modifier);
    v_food_stolen := FLOOR(v_target.food * v_resource_percent * v_reward_multiplier * v_protection_modifier);
    v_wood_stolen := FLOOR(v_target.wood * v_resource_percent * v_reward_multiplier * v_protection_modifier);
    v_stone_stolen := FLOOR(v_target.stone * v_resource_percent * v_reward_multiplier * v_protection_modifier);

    -- Calculate total value of heist
    v_total_value_stolen := v_gold_stolen + (v_food_stolen * 2) + (v_wood_stolen * 3) + (v_stone_stolen * 4);

    -- Calculate XP (scales with both levels and reward multiplier, affected by protection)
    v_xp_gained := FLOOR((20 + (v_player.level * 2) + (v_target.level * 2)) * v_reward_multiplier * v_protection_modifier);

    -- Winner takes counterattack damage: 5-15% of max health, scaled by damage multiplier
    v_attacker_health_lost := FLOOR((v_player.max_health * (0.05 + random() * 0.10)) * v_damage_multiplier);

    -- Loser takes heavy damage: 15-30% of max health, scaled by damage multiplier
    v_defender_health_lost := FLOOR((v_target.max_health * (0.15 + random() * 0.15)) * v_damage_multiplier);

    -- Award clan reputation if both players are in different clans
    IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL
       AND v_attacker_clan_id != v_defender_clan_id THEN
      v_reputation_gained := award_clan_pvp_reputation(
        v_attacker_clan_id,
        v_defender_clan_id,
        v_player.level,
        v_target.level
      );
    END IF;

    v_battle_text := format(
      '%s (Lvl %s) launched %s attack on %s (Lvl %s)%s%s! With %s attack power against %s defense, %s emerged victorious but wounded (-%s HP)! %s suffered -%s HP. Plundered: %s gold (%s%%), %s food, %s wood, %s stone. Gained %s XP!%s',
      v_player.username,
      v_player.level,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username,
      v_target.level,
      v_level_context,
      CASE WHEN v_defender_protection.is_protected THEN ' (under divine protection)' ELSE '' END,
      v_attacker_power,
      v_defender_power,
      v_player.username,
      v_attacker_health_lost,
      v_target.username,
      v_defender_health_lost,
      v_gold_stolen,
      ROUND(v_gold_percent * 100),
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen,
      v_xp_gained,
      CASE WHEN v_reputation_gained > 0
           THEN format(' [Clan gained +%s reputation]', v_reputation_gained)
           ELSE ''
      END
    );

    -- Calculate final health for both
    v_final_attacker_health := GREATEST(0, v_player.health - v_attacker_health_lost);
    v_final_defender_health := GREATEST(0, v_target.health - v_defender_health_lost);

    -- Update attacker (winner) - gets loot, XP, victory count, but takes damage
    UPDATE players
    SET
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      xp = xp + v_xp_gained,
      health = v_final_attacker_health,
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

    -- Update defender (loser) - loses resources, tracks loss, takes heavy damage
    UPDATE players
    SET
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      health = v_final_defender_health,
      total_pvp_losses = total_pvp_losses + 1,
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW(),
      incapacitated_until = CASE
        WHEN v_final_defender_health = 0 THEN NOW() + INTERVAL '1 hour'
        ELSE incapacitated_until
      END
    WHERE id = p_defender_id;

    -- Check for incapacitation on defender
    IF v_final_defender_health = 0 THEN
      v_battle_text := v_battle_text || format(' %s was critically wounded and collapsed unconscious! They cannot be attacked for 1 hour.', v_target.username);

      -- Log ALL defender incapacitations to world events (not just major/notable)
      IF NOT v_defender_protection.is_protected THEN
        PERFORM write_world_event(
          'player_incapacitated',
          format('%s (Lvl %s) was knocked unconscious by %s (Lvl %s) and lies critically wounded.',
            v_target.username,
            v_target.level,
            v_player.username,
            v_player.level
          ),
          p_defender_id,
          NULL
        );
      END IF;
    END IF;

    -- Check for incapacitation on attacker (won but took fatal damage)
    IF v_final_attacker_health = 0 THEN
      v_battle_text := v_battle_text || format(' Despite winning, %s collapsed from their wounds and is incapacitated for 1 hour!', v_player.username);

      -- Set attacker incapacitation
      UPDATE players
      SET incapacitated_until = NOW() + INTERVAL '1 hour'
      WHERE id = p_attacker_id;

      -- Log to world events
      PERFORM write_world_event(
        'player_incapacitated',
        format('%s (Lvl %s) defeated %s but collapsed from their wounds, lying critically wounded.',
          v_player.username,
          v_player.level,
          v_target.username
        ),
        p_attacker_id,
        NULL
      );
    END IF;

    -- Log ALL victories to world events (not just major/notable) unless target is protected
    IF NOT v_defender_protection.is_protected THEN
      IF v_is_legendary THEN
        -- Legendary victories (level diff 3+)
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
        -- Major battles (level 21+)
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
        -- Notable battles (level 11-20)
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
      ELSIF v_impact_level = 'minor' THEN
        -- Minor battles (level 6-10)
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
      ELSE
        -- Skirmishes (level 1-5)
        PERFORM write_world_event(
          'pvp_skirmish',
          format('%s (Lvl %s) bested %s (Lvl %s) in a skirmish.',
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
    -- Attacker loses: heavy damage 20-30% of max health, scaled by damage multiplier
    v_attacker_health_lost := FLOOR((v_player.max_health * (0.20 + random() * 0.10)) * v_damage_multiplier);

    v_battle_text := format(
      '%s (Lvl %s) attacked %s (Lvl %s)%s%s, but %s''s defenses held strong! With only %s attack power against %s defense, the assault was repelled. %s retreated wounded, losing %s health (%s%% of max).',
      v_player.username,
      v_player.level,
      v_target.username,
      v_target.level,
      v_level_context,
      CASE WHEN v_defender_protection.is_protected THEN ' (under divine protection)' ELSE '' END,
      v_target.username,
      v_attacker_power,
      v_defender_power,
      v_player.username,
      v_attacker_health_lost,
      ROUND((v_attacker_health_lost::NUMERIC / v_player.max_health) * 100)
    );

    -- Calculate final health
    v_final_attacker_health := GREATEST(0, v_player.health - v_attacker_health_lost);

    -- Update attacker (lose turns, heavy health, and record loss)
    UPDATE players
    SET
      turns = turns - 6,
      health = v_final_attacker_health,
      total_pvp_losses = total_pvp_losses + 1,
      incapacitated_until = CASE
        WHEN v_final_attacker_health = 0 THEN NOW() + INTERVAL '1 hour'
        ELSE incapacitated_until
      END,
      updated_at = NOW()
    WHERE id = p_attacker_id;

    -- Check for incapacitation
    IF v_final_attacker_health = 0 THEN
      v_battle_text := v_battle_text || format(' %s was grievously wounded and collapsed unconscious, incapacitated for 1 hour.', v_player.username);

      -- Log ALL attacker incapacitations to world events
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
    ELSE
      -- Log ALL failed attacks (where attacker survives) to world events
      IF NOT v_defender_protection.is_protected THEN
        -- Determine defense event type based on DEFENDER level
        IF v_target.level >= 21 THEN
          PERFORM write_world_event(
            'pvp_defense_major',
            format('%s (Lvl %s) successfully repelled an attack from %s (Lvl %s).',
              v_target.username,
              v_target.level,
              v_player.username,
              v_player.level
            ),
            p_defender_id,
            NULL
          );
        ELSIF v_target.level >= 11 THEN
          PERFORM write_world_event(
            'pvp_defense_notable',
            format('%s (Lvl %s) defended against %s (Lvl %s) and drove them back.',
              v_target.username,
              v_target.level,
              v_player.username,
              v_player.level
            ),
            p_defender_id,
            NULL
          );
        ELSIF v_target.level >= 6 THEN
          PERFORM write_world_event(
            'pvp_defense',
            format('%s (Lvl %s) repelled %s (Lvl %s)''s attack.',
              v_target.username,
              v_target.level,
              v_player.username,
              v_player.level
            ),
            p_defender_id,
            NULL
          );
        ELSE
          PERFORM write_world_event(
            'pvp_defense_minor',
            format('%s (Lvl %s) held their ground against %s (Lvl %s).',
              v_target.username,
              v_target.level,
              v_player.username,
              v_player.level
            ),
            p_defender_id,
            NULL
          );
        END IF;
      END IF;
    END IF;

    -- Update defender to track the attack for retaliation
    UPDATE players
    SET
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_defender_id;
  END IF;

  -- Create battle log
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

  -- Log action with all deltas
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, xp_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_attacker_id, 'pvp_attack', 6,
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen, v_xp_gained, -v_attacker_health_lost,
    v_battle_text,
    format('Lvl %s → Lvl %s (Diff: %s) | Impact: %s | Loot%%: %s | Victory: %s | Protected: %s | Rep: +%s | DamageMult: %sx',
      v_player.level, v_target.level, v_level_diff, v_impact_level,
      ROUND(v_gold_percent * 100), v_is_victory, v_defender_protection.is_protected, v_reputation_gained, v_damage_multiplier
    ),
    v_is_victory
  ) RETURNING id INTO v_log_id;

  -- Check and log protection end for both players
  PERFORM check_and_log_protection_end(p_attacker_id);
  PERFORM check_and_log_protection_end(p_defender_id);

  -- Get fresh attacker data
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
      'attackerHealthLost', v_attacker_health_lost,
      'defenderHealthLost', v_defender_health_lost,
      'xpGained', v_xp_gained,
      'levelDifference', v_level_diff,
      'rewardMultiplier', v_reward_multiplier,
      'damageMultiplier', v_damage_multiplier,
      'lootPercent', v_gold_percent,
      'impactLevel', v_impact_level,
      'legendary', v_is_legendary,
      'battleLogId', v_battle_log_id,
      'defenderProtected', v_defender_protection.is_protected,
      'reputationGained', v_reputation_gained,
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
