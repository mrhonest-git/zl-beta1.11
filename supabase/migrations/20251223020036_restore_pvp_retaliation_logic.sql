/*
  # Restore PvP Retaliation Logic

  1. Changes
    - Restore retaliation/revenge bonus (+10% power if attacking within 2 hours of being attacked)
    - Add v_is_retaliation variable and logic back to PvP function
    - Include retaliation indicator in battle text

  2. Security
    - No security changes
*/

CREATE OR REPLACE FUNCTION action_pvp_attack(
  p_attacker_id uuid,
  p_target_id uuid,
  p_battle_seed text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_target record;
  v_attacker_protection record;
  v_target_protection record;
  v_battle_seed text := p_battle_seed;
  v_level_diff int;
  v_base_attacker_power int;
  v_defender_power int;
  v_attacker_power int;
  v_attacker_won boolean;
  v_health_damage int;
  v_gold_stolen int;
  v_food_stolen int;
  v_wood_stolen int;
  v_stone_stolen int;
  v_xp_gained int;
  v_gold_percent numeric;
  v_resource_percent numeric;
  v_clan_attacker record;
  v_clan_defender record;
  v_attacker_bonus numeric := 1.0;
  v_defender_bonus numeric := 1.0;
  v_result_text text;
  v_world_event_type text;
  v_world_event_text text;
  v_attacker_clan_rep_change int := 0;
  v_defender_clan_rep_change int := 0;
  v_incapacitation_until timestamptz;
  v_attacker_clan_id uuid;
  v_defender_clan_id uuid;
  v_battle_text text;
  v_battle_log_id uuid;
  v_should_log_world_event boolean := false;
  v_is_retaliation boolean := false;
BEGIN
  -- Prevent self-attack
  IF p_attacker_id = p_target_id THEN
    RETURN json_build_object('error', 'You cannot attack yourself.');
  END IF;

  -- Check attacker protection status
  SELECT * INTO v_attacker_protection
  FROM get_protection_status(p_attacker_id);

  IF v_attacker_protection.is_protected THEN
    RETURN json_build_object(
      'error',
      'You are under New Player Protection and cannot attack other players. Protection ends 72 hours after account creation.'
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

  -- Check health
  IF v_player.health <= 0 THEN
    RETURN json_build_object('error', 'You are incapacitated and cannot attack.');
  END IF;

  -- Check if incapacitated
  IF v_player.incapacitated_until IS NOT NULL AND v_player.incapacitated_until > NOW() THEN
    RETURN json_build_object(
      'error',
      format('You are incapacitated and cannot attack until %s',
        to_char(v_player.incapacitated_until, 'YYYY-MM-DD HH24:MI:SS'))
    );
  END IF;

  -- Get target and apply regeneration
  SELECT * INTO v_target FROM apply_turn_regen(p_target_id);

  IF v_target IS NULL THEN
    RETURN json_build_object('error', 'Target not found');
  END IF;

  SELECT * INTO v_target FROM apply_health_regen(p_target_id);

  -- Get protection status for both players
  SELECT * INTO v_target_protection FROM get_protection_status(p_target_id);

  -- Calculate level difference
  v_level_diff := v_player.level - v_target.level;

  -- Prevent attacking players 5+ levels below
  IF v_level_diff >= 5 THEN
    RETURN json_build_object('error', 'This player is too weak. You can only attack players within 5 levels below you.');
  END IF;

  -- Check for retaliation (if this target attacked the player within last 2 hours)
  IF v_player.last_attacked_by = p_target_id
     AND v_player.last_attacked_at IS NOT NULL
     AND (NOW() - v_player.last_attacked_at) < INTERVAL '2 hours' THEN
    v_is_retaliation := true;
  END IF;

  -- Get clan IDs for both players
  SELECT clan_id INTO v_attacker_clan_id
  FROM clan_members
  WHERE player_id = p_attacker_id;

  SELECT clan_id INTO v_defender_clan_id
  FROM clan_members
  WHERE player_id = p_target_id;

  -- Get clan bonuses
  SELECT c.clan_type, c.bonuses_disabled_until
  INTO v_clan_attacker
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_attacker_id;

  SELECT c.clan_type, c.bonuses_disabled_until
  INTO v_clan_defender
  FROM clan_members cm
  INNER JOIN clans c ON c.id = cm.clan_id
  WHERE cm.player_id = p_target_id;

  -- Apply clan bonuses if active
  IF v_clan_attacker.clan_type IS NOT NULL AND
     (v_clan_attacker.bonuses_disabled_until IS NULL OR v_clan_attacker.bonuses_disabled_until < NOW()) THEN
    IF v_clan_attacker.clan_type = 'WAR' THEN
      v_attacker_bonus := 1.05;
    END IF;
  END IF;

  IF v_clan_defender.clan_type IS NOT NULL AND
     (v_clan_defender.bonuses_disabled_until IS NULL OR v_clan_defender.bonuses_disabled_until < NOW()) THEN
    IF v_clan_defender.clan_type = 'WAR' THEN
      v_defender_bonus := 1.05;
    ELSIF v_clan_defender.clan_type = 'DEFENSE' THEN
      v_defender_bonus := 0.92;
    END IF;
  END IF;

  -- Calculate stakes based on levels
  -- Gold: 10% base + 0.5% per level (caps at 30%)
  v_gold_percent := LEAST(0.30, 0.10 + (v_player.level * 0.005));
  -- Resources: 5% base + 0.25% per level (caps at 15%)
  v_resource_percent := LEAST(0.15, 0.05 + (v_player.level * 0.0025));

  -- Calculate health damage
  v_health_damage := GREATEST(8, FLOOR(v_target.max_health * 0.15));

  -- Calculate potential losses
  v_gold_stolen := FLOOR(v_target.gold * v_gold_percent);
  v_food_stolen := FLOOR(v_target.food * v_resource_percent);
  v_wood_stolen := FLOOR(v_target.wood * v_resource_percent);
  v_stone_stolen := FLOOR(v_target.stone * v_resource_percent);

  -- Calculate XP reward (doubled from base)
  v_xp_gained := 50 + (v_target.level * 10);
  IF v_level_diff < 0 THEN
    v_xp_gained := v_xp_gained + (ABS(v_level_diff) * 6);
  END IF;

  -- Calculate combat power (level has 0.75x impact - increased from 0.5x)
  v_base_attacker_power := v_player.attack + FLOOR(v_player.level * 0.75) + FLOOR(seeded_random(v_battle_seed) * 20);
  v_attacker_power := FLOOR(v_base_attacker_power * v_attacker_bonus);
  
  -- Apply retaliation bonus (+10% power)
  IF v_is_retaliation THEN
    v_attacker_power := FLOOR(v_attacker_power * 1.10);
  END IF;
  
  v_defender_power := v_target.defense + FLOOR(v_target.level * 0.75) + FLOOR(seeded_random(v_battle_seed || 'def') * 20);
  v_defender_power := FLOOR(v_defender_power * v_defender_bonus);

  v_attacker_won := v_attacker_power > v_defender_power;

  -- Apply new player protection modifiers (80% reduction) if target is protected
  IF v_target_protection.is_protected THEN
    v_health_damage := FLOOR(v_health_damage * 0.2);
    v_gold_stolen := FLOOR(v_gold_stolen * 0.2);
    v_food_stolen := FLOOR(v_food_stolen * 0.2);
    v_wood_stolen := FLOOR(v_wood_stolen * 0.2);
    v_stone_stolen := FLOOR(v_stone_stolen * 0.2);
    v_xp_gained := FLOOR(v_xp_gained * 0.2);
  END IF;

  -- Deduct attacker turns
  UPDATE players SET turns = turns - 6 WHERE id = p_attacker_id;

  IF v_attacker_won THEN
    -- ATTACKER WON
    -- Build detailed battle text
    v_battle_text := format(
      '%s [Lv.%s] defeated %s [Lv.%s] in combat%s, stealing %s gold, %s food, %s wood, %s stone',
      v_player.username,
      v_player.level,
      v_target.username,
      v_target.level,
      CASE WHEN v_is_retaliation THEN ' (REVENGE)' ELSE '' END,
      v_gold_stolen,
      v_food_stolen,
      v_wood_stolen,
      v_stone_stolen
    );

    v_result_text := format(
      E'⚔️ BATTLE VICTORY ⚔️\n\n' ||
      'You defeated %s [Lv.%s] in combat!%s\n\n' ||
      '═══════════════════════════════════\n' ||
      'COMBAT BREAKDOWN:\n' ||
      '═══════════════════════════════════\n' ||
      'Your Attack Power: %s (Base: %s | Bonus: +%s%%%s)\n' ||
      '  ├─ Attack: %s\n' ||
      '  ├─ Level Bonus: %s\n' ||
      '  └─ Random Roll: %s\n\n' ||
      'Their Defense Power: %s (Bonus: %s%%)\n' ||
      '  ├─ Defense: %s\n' ||
      '  ├─ Level Bonus: %s\n' ||
      '  └─ Random Roll: %s\n\n' ||
      '═══════════════════════════════════\n' ||
      'SPOILS OF WAR:\n' ||
      '═══════════════════════════════════\n' ||
      '🏆 +%s XP\n' ||
      '💰 +%s Gold (%s%% of enemy treasury)\n' ||
      '🌾 +%s Food (%s%% of enemy stores)\n' ||
      '🪵 +%s Wood (%s%% of enemy stores)\n' ||
      '🪨 +%s Stone (%s%% of enemy stores)\n\n' ||
      'Their Losses:\n' ||
      '💔 -%s Health\n' ||
      '⏱️ Cost: 6 turns%s',
      v_target.username,
      v_target.level,
      CASE WHEN v_is_retaliation THEN E'\n🔥 REVENGE ATTACK! (+10% combat power)' ELSE '' END,
      v_attacker_power,
      v_base_attacker_power,
      ROUND((v_attacker_bonus - 1) * 100),
      CASE WHEN v_is_retaliation THEN ' + 10% revenge' ELSE '' END,
      v_player.attack,
      FLOOR(v_player.level * 0.75),
      FLOOR(seeded_random(v_battle_seed) * 20),
      v_defender_power,
      ROUND((v_defender_bonus - 1) * 100),
      v_target.defense,
      FLOOR(v_target.level * 0.75),
      FLOOR(seeded_random(v_battle_seed || 'def') * 20),
      v_xp_gained,
      v_gold_stolen,
      ROUND(v_gold_percent * 100),
      v_food_stolen,
      ROUND(v_resource_percent * 100),
      v_wood_stolen,
      ROUND(v_resource_percent * 100),
      v_stone_stolen,
      ROUND(v_resource_percent * 100),
      v_health_damage,
      CASE WHEN v_target_protection.is_protected THEN E'\n\n⚠️ Target under New Player Protection - gains/losses reduced by 80%' ELSE '' END
    );

    -- Update attacker resources
    UPDATE players
    SET
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      xp = xp + v_xp_gained
    WHERE id = p_attacker_id;

    -- Update target with last_attacked tracking
    UPDATE players
    SET
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      health = GREATEST(0, health - v_health_damage),
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_target_id;

    -- Check if target was incapacitated (ALWAYS log to world events)
    IF v_target.health - v_health_damage <= 0 THEN
      v_incapacitation_until := NOW() + INTERVAL '2 hours';
      UPDATE players SET incapacitated_until = v_incapacitation_until WHERE id = p_target_id;

      v_result_text := v_result_text || E'\n\n💀 Enemy INCAPACITATED for 2 hours!';
      v_world_event_type := 'player_incapacitated';
      v_should_log_world_event := true;
    -- Check if high-level battle (25+) or significant level difference
    ELSIF v_player.level >= 25 OR ABS(v_level_diff) >= 5 THEN
      v_should_log_world_event := true;
      IF ABS(v_level_diff) >= 5 THEN
        v_world_event_type := 'pvp_level_mismatch';
      ELSIF v_player.level >= 25 THEN
        v_world_event_type := 'pvp_war';
      END IF;
    END IF;

    -- Clan reputation changes (if both in clans)
    IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL THEN
      v_attacker_clan_rep_change := 10 + GREATEST(0, v_level_diff * 2);
      v_defender_clan_rep_change := -FLOOR(v_attacker_clan_rep_change * 0.5);

      -- Update clan reputations
      UPDATE clans
      SET reputation = reputation + v_attacker_clan_rep_change
      WHERE id = v_attacker_clan_id;

      UPDATE clans
      SET reputation = GREATEST(0, reputation + v_defender_clan_rep_change)
      WHERE id = v_defender_clan_id;

      -- Log clan reputation changes using CLAN IDs
      PERFORM log_clan_reputation_change(
        v_attacker_clan_id,
        v_attacker_clan_rep_change,
        format('Defeated %s in PvP', v_target.username),
        json_build_object('target_level', v_target.level, 'level_diff', v_level_diff)
      );

      PERFORM log_clan_reputation_change(
        v_defender_clan_id,
        v_defender_clan_rep_change,
        format('Defeated by %s in PvP', v_player.username),
        json_build_object('attacker_level', v_player.level, 'level_diff', v_level_diff)
      );
    END IF;

    -- Create battle log entry
    INSERT INTO battle_logs (
      attacker_id, defender_id,
      attacker_username, defender_username,
      winner_id, attacker_power, defender_power,
      gold_stolen, food_stolen, wood_stolen, stone_stolen,
      battle_seed, battle_text
    ) VALUES (
      p_attacker_id, p_target_id,
      v_player.username, v_target.username,
      p_attacker_id, v_attacker_power, v_defender_power,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
      v_battle_seed, v_battle_text
    ) RETURNING id INTO v_battle_log_id;

    -- Log actions
    INSERT INTO action_logs (player_id, action_type, result_text, success, turns_spent, xp_delta)
    VALUES (p_attacker_id, 'pvp_attack', v_result_text, true, 6, v_xp_gained);

    INSERT INTO action_logs (player_id, action_type, result_text, success, health_delta)
    VALUES (
      p_target_id,
      'pvp_defend',
      format(
        E'💔 DEFEATED IN BATTLE 💔\n\nYou were attacked by %s [Lv.%s] and defeated!%s\n\nLosses:\n💔 -%s Health\n💰 -%s Gold\n🌾 -%s Food\n🪵 -%s Wood\n🪨 -%s Stone%s',
        v_player.username,
        v_player.level,
        CASE WHEN v_is_retaliation THEN E'\n⚠️ This was a REVENGE ATTACK!' ELSE '' END,
        v_health_damage,
        v_gold_stolen,
        v_food_stolen,
        v_wood_stolen,
        v_stone_stolen,
        CASE WHEN v_target_protection.is_protected THEN E'\n\n🛡️ New Player Protection reduced losses by 80%' ELSE '' END
      ),
      false,
      -v_health_damage
    );

    -- Only log world event if significant
    IF v_should_log_world_event THEN
      v_world_event_text := format(
        '%s [Lv.%s] defeated %s [Lv.%s] in %s!',
        v_player.username,
        v_player.level,
        v_target.username,
        v_target.level,
        CASE v_world_event_type
          WHEN 'pvp_war' THEN 'a high-level battle'
          WHEN 'pvp_level_mismatch' THEN 'an intense fight'
          WHEN 'player_incapacitated' THEN 'battle, leaving them incapacitated'
          ELSE 'combat'
        END
      );

      INSERT INTO world_events (event_type, public_text, related_player_id, related_target_id)
      VALUES (v_world_event_type, v_world_event_text, p_attacker_id, p_target_id);
    END IF;

    RETURN json_build_object('resultText', v_result_text);

  ELSE
    -- ATTACKER LOST
    -- Attacker takes minor losses
    v_health_damage := FLOOR(v_health_damage * 0.3);
    v_gold_stolen := FLOOR(v_gold_stolen * 0.3);
    v_food_stolen := FLOOR(v_food_stolen * 0.3);

    v_battle_text := format(
      '%s [Lv.%s] attacked %s [Lv.%s] but was repelled%s',
      v_player.username,
      v_player.level,
      v_target.username,
      v_target.level,
      CASE WHEN v_is_retaliation THEN ' (failed revenge attempt)' ELSE '' END
    );

    v_result_text := format(
      E'💔 BATTLE DEFEAT 💔\n\n' ||
      'You were repelled by %s [Lv.%s]!%s\n\n' ||
      '═══════════════════════════════════\n' ||
      'COMBAT BREAKDOWN:\n' ||
      '═══════════════════════════════════\n' ||
      'Your Attack Power: %s (Base: %s | Bonus: +%s%%%s)\n' ||
      '  ├─ Attack: %s\n' ||
      '  ├─ Level Bonus: %s\n' ||
      '  └─ Random Roll: %s\n\n' ||
      'Their Defense Power: %s (Bonus: %s%%)\n' ||
      '  ├─ Defense: %s\n' ||
      '  ├─ Level Bonus: %s\n' ||
      '  └─ Random Roll: %s\n\n' ||
      '═══════════════════════════════════\n' ||
      'YOUR LOSSES:\n' ||
      '═══════════════════════════════════\n' ||
      '💔 -%s Health\n' ||
      '💰 -%s Gold\n' ||
      '🌾 -%s Food\n' ||
      '⏱️ Cost: 6 turns',
      v_target.username,
      v_target.level,
      CASE WHEN v_is_retaliation THEN E'\n❌ Your revenge attempt failed!' ELSE '' END,
      v_attacker_power,
      v_base_attacker_power,
      ROUND((v_attacker_bonus - 1) * 100),
      CASE WHEN v_is_retaliation THEN ' + 10% revenge' ELSE '' END,
      v_player.attack,
      FLOOR(v_player.level * 0.75),
      FLOOR(seeded_random(v_battle_seed) * 20),
      v_defender_power,
      ROUND((v_defender_bonus - 1) * 100),
      v_target.defense,
      FLOOR(v_target.level * 0.75),
      FLOOR(seeded_random(v_battle_seed || 'def') * 20),
      v_health_damage,
      v_gold_stolen,
      v_food_stolen
    );

    -- Update attacker (loses resources)
    UPDATE players
    SET
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      health = GREATEST(0, health - v_health_damage)
    WHERE id = p_attacker_id;

    -- Target gains minor resources and track who attacked them
    UPDATE players
    SET
      gold = gold + FLOOR(v_gold_stolen * 0.5),
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_target_id;

    -- Check if attacker was incapacitated
    IF v_player.health - v_health_damage <= 0 THEN
      v_incapacitation_until := NOW() + INTERVAL '2 hours';
      UPDATE players SET incapacitated_until = v_incapacitation_until WHERE id = p_attacker_id;

      v_result_text := v_result_text || E'\n\n💀 You are INCAPACITATED for 2 hours!';
    END IF;

    -- Create battle log entry
    INSERT INTO battle_logs (
      attacker_id, defender_id,
      attacker_username, defender_username,
      winner_id, attacker_power, defender_power,
      gold_stolen, food_stolen, wood_stolen, stone_stolen,
      battle_seed, battle_text
    ) VALUES (
      p_attacker_id, p_target_id,
      v_player.username, v_target.username,
      p_target_id, v_attacker_power, v_defender_power,
      0, 0, 0, 0,
      v_battle_seed, v_battle_text
    ) RETURNING id INTO v_battle_log_id;

    -- Log actions
    INSERT INTO action_logs (player_id, action_type, result_text, success, turns_spent, health_delta)
    VALUES (p_attacker_id, 'pvp_attack', v_result_text, false, 6, -v_health_damage);

    INSERT INTO action_logs (player_id, action_type, result_text, success)
    VALUES (
      p_target_id,
      'pvp_defend',
      format(
        E'🛡️ DEFENDED SUCCESSFULLY 🛡️\n\nYou repelled an attack from %s [Lv.%s]!%s\n\nYour defenses held strong.\n\nMinor Gains:\n💰 +%s Gold',
        v_player.username,
        v_player.level,
        CASE WHEN v_is_retaliation THEN E'\n⚠️ This was a revenge attempt!' ELSE '' END,
        FLOOR(v_gold_stolen * 0.5)
      ),
      true
    );

    -- No world events for failed attacks

    RETURN json_build_object('resultText', v_result_text);
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION action_pvp_attack(uuid, uuid, text) TO authenticated;
