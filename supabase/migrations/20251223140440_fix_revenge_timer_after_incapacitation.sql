/*
  # Fix Revenge Timer After Incapacitation

  ## Overview
  When a player is knocked down (incapacitated for 2 hours), their 2-hour revenge window now starts when they wake up, not when they were attacked.

  ## Changes
    - Modified action_pvp_attack to set last_attacked_at to incapacitation end time when player is knocked down
    - This ensures the full 2-hour revenge window is available after waking up
    - If player is not incapacitated, revenge timer starts immediately as before

  ## Impact
    - Players who get knocked down will have a full 2-hour window to revenge attack when they wake up
    - Previously, the timer was running while they were incapacitated, wasting part of the revenge window
*/

DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

CREATE OR REPLACE FUNCTION action_pvp_attack(
  p_attacker_id UUID,
  p_target_id UUID
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player RECORD;
  v_target RECORD;
  v_attacker_power INTEGER;
  v_defender_power INTEGER;
  v_base_attacker_power INTEGER;
  v_gold_stolen INTEGER;
  v_food_stolen INTEGER;
  v_wood_stolen INTEGER;
  v_stone_stolen INTEGER;
  v_result_text TEXT;
  v_battle_text TEXT;
  v_world_event_text TEXT;
  v_world_event_type TEXT;
  v_should_log_world_event BOOLEAN := false;
  v_attacker_bonus NUMERIC := 1.0;
  v_defender_bonus NUMERIC := 1.0;
  v_battle_seed TEXT;
  v_level_diff INTEGER;
  v_xp_gained INTEGER;
  v_health_damage INTEGER;
  v_new_xp INTEGER;
  v_new_level INTEGER;
  v_level_up_result json;
  v_levels_gained INTEGER;
  v_is_retaliation BOOLEAN := FALSE;
  v_target_protection RECORD;
  v_incapacitation_until TIMESTAMPTZ;
  v_attacker_clan_id UUID;
  v_defender_clan_id UUID;
  v_attacker_clan_rep_change INTEGER := 0;
  v_defender_clan_rep_change INTEGER := 0;
  v_attacker_clan_prestige_change INTEGER := 0;
  v_defender_last_attacked_at TIMESTAMPTZ;
BEGIN
  -- Get attacker data
  SELECT * INTO v_player FROM players WHERE id = p_attacker_id;
  IF v_player IS NULL THEN
    RAISE EXCEPTION 'Attacker not found';
  END IF;

  -- Check if attacker is incapacitated
  IF v_player.incapacitated_until IS NOT NULL AND v_player.incapacitated_until > NOW() THEN
    RAISE EXCEPTION 'You are incapacitated until % and cannot attack', TO_CHAR(v_player.incapacitated_until, 'HH24:MI Mon DD');
  END IF;

  -- Get target data
  SELECT * INTO v_target FROM players WHERE id = p_target_id;
  IF v_target IS NULL THEN
    RAISE EXCEPTION 'Target not found';
  END IF;

  -- Check if target is incapacitated
  IF v_target.incapacitated_until IS NOT NULL AND v_target.incapacitated_until > NOW() THEN
    RAISE EXCEPTION 'Target is incapacitated and cannot be attacked until %', TO_CHAR(v_target.incapacitated_until, 'HH24:MI Mon DD');
  END IF;

  -- Check if attacker can afford
  IF v_player.turns < 6 THEN
    RAISE EXCEPTION 'You need at least 6 turns to attack';
  END IF;

  -- Cannot attack self
  IF p_attacker_id = p_target_id THEN
    RAISE EXCEPTION 'You cannot attack yourself';
  END IF;

  -- Check if attacker's clan is at war with target's clan
  v_attacker_clan_id := (SELECT clan_id FROM clan_members WHERE player_id = p_attacker_id);
  v_defender_clan_id := (SELECT clan_id FROM clan_members WHERE player_id = p_target_id);

  -- Check for retaliation opportunity
  IF v_target.last_attacked_by = p_attacker_id AND v_target.last_attacked_at > NOW() - INTERVAL '6 hours' THEN
    v_is_retaliation := FALSE;
  ELSIF v_player.last_attacked_by = p_target_id AND v_player.last_attacked_at > NOW() - INTERVAL '6 hours' THEN
    v_is_retaliation := TRUE;
  END IF;

  -- Determine base attacker power
  v_base_attacker_power := v_player.attack + (v_player.level * 2);
  v_attacker_bonus := 1.0;

  -- Apply retaliation bonus
  IF v_is_retaliation THEN
    v_attacker_bonus := v_attacker_bonus + 0.10;
  END IF;

  -- Clan bonuses for attacker
  IF v_attacker_clan_id IS NOT NULL THEN
    DECLARE
      v_clan_bonuses RECORD;
    BEGIN
      SELECT * INTO v_clan_bonuses FROM get_clan_bonuses(p_attacker_id) LIMIT 1;
      IF v_clan_bonuses.bonuses_active AND v_clan_bonuses.clan_type = 'WAR' THEN
        v_attacker_bonus := v_attacker_bonus + 0.05;
      END IF;
    END;
  END IF;

  -- Clan bonuses for defender
  IF v_defender_clan_id IS NOT NULL THEN
    DECLARE
      v_clan_bonuses RECORD;
    BEGIN
      SELECT * INTO v_clan_bonuses FROM get_clan_bonuses(p_target_id) LIMIT 1;
      IF v_clan_bonuses.bonuses_active AND v_clan_bonuses.clan_type = 'DEFENSE' THEN
        v_defender_bonus := v_defender_bonus + 0.08;
      END IF;
    END;
  END IF;

  -- Generate deterministic battle seed
  v_battle_seed := MD5(p_attacker_id::text || p_target_id::text || NOW()::text);

  -- Calculate powers with randomness
  v_attacker_power := FLOOR(
    (v_base_attacker_power + FLOOR(seeded_random(v_battle_seed || '-1') * 5)) * v_attacker_bonus
  );
  v_defender_power := FLOOR(
    (v_target.defense + (v_target.level * 2) + FLOOR(seeded_random(v_battle_seed || '-2') * 5)) * v_defender_bonus
  );

  v_level_diff := v_player.level - v_target.level;

  -- Check target protection
  SELECT
    (temporary_protection_until IS NOT NULL AND temporary_protection_until > NOW()) as is_protected,
    temporary_protection_until
  INTO v_target_protection
  FROM players
  WHERE id = p_target_id;

  -- Combat resolution
  IF v_attacker_power > v_defender_power THEN
    -- VICTORY logic
    v_xp_gained := 40 + (ABS(v_level_diff) * 8);
    v_health_damage := FLOOR(v_target.max_health * 0.35);

    -- Calculate stolen resources (20% of target's resources)
    v_gold_stolen := FLOOR(v_target.gold * 0.20);
    v_food_stolen := FLOOR(v_target.food * 0.20);
    v_wood_stolen := FLOOR(v_target.wood * 0.20);
    v_stone_stolen := FLOOR(v_target.stone * 0.20);

    -- Apply protection reduction if active
    IF v_target_protection.is_protected THEN
      v_gold_stolen := FLOOR(v_gold_stolen * 0.2);
      v_food_stolen := FLOOR(v_food_stolen * 0.2);
      v_wood_stolen := FLOOR(v_wood_stolen * 0.2);
      v_stone_stolen := FLOOR(v_stone_stolen * 0.2);
      v_xp_gained := FLOOR(v_xp_gained * 0.2);
    END IF;

    v_result_text := FORMAT(
      E'⚔️ GLORIOUS VICTORY! ⚔️\n\nYou successfully raided %s [Lv.%s] in combat!\n\n═══════════════════════════════════\nCOMBAT BREAKDOWN:\n═══════════════════════════════════\nYour Attack Power: %s (Base: %s | Bonus: +%s%%)\n  ├─ Attack: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s%s\n\nTheir Defense Power: %s (Bonus: %s%%)\n  ├─ Defense: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\n═══════════════════════════════════\nYour Spoils:\n💰 +%s Gold\n🍖 +%s Food\n🪵 +%s Wood\n🪨 +%s Stone\n⭐ +%s XP\n💔 Dealt %s damage to target\n⏱️ Cost: 6 turns%s',
      v_target.username,
      v_target.level,
      v_attacker_power,
      v_base_attacker_power,
      ROUND(((v_attacker_bonus - 1.0) * 100) + CASE WHEN v_is_retaliation THEN 10 ELSE 0 END),
      v_player.attack,
      v_player.level * 2,
      FLOOR(seeded_random(v_battle_seed || '-1') * 5),
      CASE WHEN v_is_retaliation THEN E'\n  └─ Retaliation Bonus: +10%' ELSE '' END,
      v_defender_power,
      ROUND((v_defender_bonus - 1.0) * 100),
      v_target.defense,
      v_target.level * 2,
      FLOOR(seeded_random(v_battle_seed || '-2') * 5),
      v_gold_stolen,
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen,
      v_xp_gained,
      v_health_damage,
      CASE WHEN v_target_protection.is_protected THEN E'\n\n⚠️ Target under New Player Protection - gains/losses reduced by 80%' ELSE '' END
    );

    -- Calculate level up
    v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
    v_new_level := (v_level_up_result->>'level')::INTEGER;
    v_new_xp := (v_level_up_result->>'xp')::INTEGER;
    v_levels_gained := v_new_level - v_player.level;

    -- Update attacker resources with level-up
    UPDATE players
    SET
      level = v_new_level,
      xp = v_new_xp,
      max_health = max_health + (v_levels_gained * 20),
      health = LEAST(health + (v_levels_gained * 20), max_health + (v_levels_gained * 20)),
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      total_pvp_wins = total_pvp_wins + 1,
      turns = turns - 6
    WHERE id = p_attacker_id;

    -- Add level-up message if leveled
    IF v_levels_gained > 0 THEN
      v_result_text := v_result_text || FORMAT(E'\n\n🎉 LEVEL UP! You are now level %s! (+%s max HP)', v_new_level, v_levels_gained * 20);
    END IF;

    -- Check if target will be incapacitated to determine revenge timer start
    IF v_target.health - v_health_damage <= 0 THEN
      -- Set revenge timer to start when they wake up (2 hours from now)
      v_incapacitation_until := NOW() + INTERVAL '2 hours';
      v_defender_last_attacked_at := v_incapacitation_until;

      UPDATE players
      SET
        incapacitated_until = v_incapacitation_until,
        gold = GREATEST(0, gold - v_gold_stolen),
        food = GREATEST(0, food - v_food_stolen),
        wood = GREATEST(0, wood - v_wood_stolen),
        stone = GREATEST(0, stone - v_stone_stolen),
        health = 0,
        last_attacked_by = p_attacker_id,
        last_attacked_at = v_defender_last_attacked_at,
        total_pvp_losses = total_pvp_losses + 1
      WHERE id = p_target_id;

      v_result_text := v_result_text || E'\n\n💀 Enemy INCAPACITATED for 2 hours!';
      v_world_event_type := 'player_incapacitated';
      v_should_log_world_event := true;
    ELSE
      -- Not incapacitated, revenge timer starts now
      v_defender_last_attacked_at := NOW();

      UPDATE players
      SET
        gold = GREATEST(0, gold - v_gold_stolen),
        food = GREATEST(0, food - v_food_stolen),
        wood = GREATEST(0, wood - v_wood_stolen),
        stone = GREATEST(0, stone - v_stone_stolen),
        health = GREATEST(0, health - v_health_damage),
        last_attacked_by = p_attacker_id,
        last_attacked_at = v_defender_last_attacked_at,
        total_pvp_losses = total_pvp_losses + 1
      WHERE id = p_target_id;

      -- Check if high-level battle (25+) or significant level difference
      IF v_player.level >= 25 OR ABS(v_level_diff) >= 5 THEN
        v_should_log_world_event := true;
        IF ABS(v_level_diff) >= 5 THEN
          v_world_event_type := 'pvp_level_mismatch';
        ELSIF v_player.level >= 25 THEN
          v_world_event_type := 'pvp_war';
        END IF;
      END IF;
    END IF;

    -- Clan reputation and prestige changes (if both in clans)
    IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL THEN
      -- Reputation (decays)
      v_attacker_clan_rep_change := 10 + GREATEST(0, v_level_diff * 2);
      v_defender_clan_rep_change := -FLOOR(v_attacker_clan_rep_change * 0.5);

      UPDATE clans SET reputation = reputation + v_attacker_clan_rep_change WHERE id = v_attacker_clan_id;
      UPDATE clans SET reputation = reputation + v_defender_clan_rep_change WHERE id = v_defender_clan_id;

      INSERT INTO clan_reputation_log (clan_id, delta, reason, details)
      VALUES
        (v_attacker_clan_id, v_attacker_clan_rep_change, 'pvp_victory', jsonb_build_object('player_id', p_attacker_id, 'target_clan_id', v_defender_clan_id)),
        (v_defender_clan_id, v_defender_clan_rep_change, 'pvp_loss', jsonb_build_object('player_id', p_target_id, 'attacker_clan_id', v_attacker_clan_id));

      -- PvP Prestige (does not decay)
      v_attacker_clan_prestige_change := 5;

      -- Level advantage bonus (+1 per level above target)
      IF v_level_diff > 0 THEN
        v_attacker_clan_prestige_change := v_attacker_clan_prestige_change + v_level_diff;
      END IF;

      -- Victory against higher level bonus (+3)
      IF v_level_diff < 0 THEN
        v_attacker_clan_prestige_change := v_attacker_clan_prestige_change + 3;
      END IF;

      -- Award prestige
      PERFORM log_clan_pvp_prestige_change(
        v_attacker_clan_id,
        v_attacker_clan_prestige_change,
        'pvp_victory',
        json_build_object('player_id', p_attacker_id, 'target_player_id', p_target_id, 'level_diff', v_level_diff)
      );
    END IF;

    v_battle_text := FORMAT(
      E'⚔️ %s [Lv.%s] DEFEATED %s [Lv.%s]\n\n💥 Power: %s vs %s\n💰 Plundered: %s gold, %s food, %s wood, %s stone\n💔 Dealt %s damage%s',
      v_player.username,
      v_player.level,
      v_target.username,
      v_target.level,
      v_attacker_power,
      v_defender_power,
      v_gold_stolen,
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen,
      v_health_damage,
      CASE WHEN v_target.health - v_health_damage <= 0 THEN E'\n💀 Target INCAPACITATED!' ELSE '' END
    );

    INSERT INTO battle_log (attacker_id, defender_id, attacker_won, battle_text, created_at)
    VALUES (p_attacker_id, p_target_id, true, v_battle_text, NOW());

    -- Log action with xp_delta
    INSERT INTO action_logs (player_id, action_type, result_text, success, turns_spent, xp_delta, health_delta)
    VALUES (
      p_attacker_id,
      'pvp_attack',
      v_result_text,
      true,
      6,
      v_xp_gained,
      0
    );

    -- Create attack notification for defender
    INSERT INTO notifications (player_id, type, title, message, action_type)
    VALUES (
      p_target_id,
      'pvp_attack',
      'You were attacked!',
      FORMAT('%s [Lv.%s] attacked you and stole %s gold!', v_player.username, v_player.level, v_gold_stolen),
      'none'
    );

    -- Log to world events if significant
    IF v_should_log_world_event THEN
      v_world_event_text := FORMAT(
        E'⚔️ %s [Lv.%s] has DEFEATED %s [Lv.%s] in battle!%s',
        v_player.username,
        v_player.level,
        v_target.username,
        v_target.level,
        CASE
          WHEN v_target.health - v_health_damage <= 0 THEN E'\n💀 Target was INCAPACITATED!'
          ELSE ''
        END
      );

      INSERT INTO world_events (event_type, public_text, related_player_id, related_target_id)
      VALUES (v_world_event_type, v_world_event_text, p_attacker_id, p_target_id);
    END IF;

    RETURN json_build_object(
      'resultText', v_result_text
    );

  ELSE
    -- DEFEAT logic (attacker loses)
    v_health_damage := FLOOR(v_player.max_health * 0.29);

    UPDATE players
    SET turns = turns - 6, health = GREATEST(0, health - v_health_damage), total_pvp_losses = total_pvp_losses + 1
    WHERE id = p_attacker_id;

    UPDATE players
    SET total_pvp_wins = total_pvp_wins + 1
    WHERE id = p_target_id;

    v_result_text := FORMAT(
      E'💀 BATTLE DEFEAT 💀\n\nYou were defeated by %s [Lv.%s] in combat!\n\n═══════════════════════════════════\nCOMBAT BREAKDOWN:\n═══════════════════════════════════\nYour Attack Power: %s (Base: %s | Bonus: +%s%%)\n  ├─ Attack: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\nTheir Defense Power: %s (Bonus: %s%%)\n  ├─ Defense: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\n═══════════════════════════════════\nYour Losses:\n💔 -%s Health\n⏱️ Cost: 6 turns',
      v_target.username,
      v_target.level,
      v_attacker_power,
      v_base_attacker_power,
      ROUND(((v_attacker_bonus - 1.0) * 100) + CASE WHEN v_is_retaliation THEN 10 ELSE 0 END),
      v_player.attack,
      v_player.level * 2,
      FLOOR(seeded_random(v_battle_seed || '-1') * 5),
      v_defender_power,
      ROUND((v_defender_bonus - 1.0) * 100),
      v_target.defense,
      v_target.level * 2,
      FLOOR(seeded_random(v_battle_seed || '-2') * 5),
      v_health_damage
    );

    v_battle_text := FORMAT(
      E'🛡️ %s [Lv.%s] DEFENDED against %s [Lv.%s]\n\n💥 Power: %s vs %s\n💔 Attacker took %s damage',
      v_target.username,
      v_target.level,
      v_player.username,
      v_player.level,
      v_defender_power,
      v_attacker_power,
      v_health_damage
    );

    INSERT INTO battle_log (attacker_id, defender_id, attacker_won, battle_text, created_at)
    VALUES (p_attacker_id, p_target_id, false, v_battle_text, NOW());

    -- Log action
    INSERT INTO action_logs (player_id, action_type, result_text, success, turns_spent, xp_delta, health_delta)
    VALUES (
      p_attacker_id,
      'pvp_attack',
      v_result_text,
      false,
      6,
      0,
      -v_health_damage
    );

    RETURN json_build_object(
      'resultText', v_result_text
    );
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION action_pvp_attack(UUID, UUID) TO authenticated;