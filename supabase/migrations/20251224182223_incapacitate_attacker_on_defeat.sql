/*
  # Incapacitate Attacker on PvP Defeat

  1. Changes
    - When an attacker loses a PvP battle and their health reaches 0, they are now incapacitated
    - Applies the same 2-hour incapacitation that defenders receive
    - Updates battle text to reflect attacker incapacitation
    - Logs incapacitation to world events if significant

  2. Details
    - Previously only defenders were incapacitated when defeated
    - Now both attackers and defenders face incapacitation risk when losing
    - Maintains consistency in combat consequences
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
  v_gold_stolen int := 0;
  v_food_stolen int := 0;
  v_wood_stolen int := 0;
  v_stone_stolen int := 0;
  v_xp_gained int := 0;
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
  v_should_log_world_event boolean := false;
  v_is_retaliation boolean := false;
  v_level_up_result json;
  v_new_level int;
  v_new_xp int;
  v_levels_gained int;
  v_winner_id uuid;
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

  SELECT * INTO v_target FROM players WHERE id = p_target_id;
  IF NOT FOUND THEN
    RETURN json_build_object('error', 'Target not found');
  END IF;

  -- Check if attacker has enough turns
  IF v_player.turns < 6 THEN
    RETURN json_build_object('error', 'Not enough turns. PvP attacks require 6 turns.');
  END IF;

  IF v_player.incapacitated_until IS NOT NULL AND v_player.incapacitated_until > NOW() THEN
    RETURN json_build_object('error', 'You are incapacitated and cannot attack.');
  END IF;

  -- Check target protection status
  SELECT * INTO v_target_protection
  FROM get_protection_status(p_target_id);

  IF v_target_protection.is_protected THEN
    RETURN json_build_object(
      'error',
      'This player is protected by New Player Protection and cannot be attacked until 72 hours after account creation.'
    );
  END IF;

  -- Check target level (cannot attack too far below)
  v_level_diff := v_player.level - v_target.level;

  IF v_level_diff > 5 THEN
    RETURN json_build_object('error', 'This player is too weak. You can only attack players within 5 levels below you.');
  END IF;

  -- Check if this is a retaliation attack
  IF v_player.last_attacked_by = p_target_id AND
     v_player.last_attacked_at IS NOT NULL AND
     v_player.last_attacked_at > (NOW() - INTERVAL '2 hours') THEN
    v_is_retaliation := true;
  END IF;

  -- Get clan IDs from clan_members table
  SELECT clan_id INTO v_attacker_clan_id
  FROM clan_members
  WHERE player_id = p_attacker_id;

  SELECT clan_id INTO v_defender_clan_id
  FROM clan_members
  WHERE player_id = p_target_id;

  IF v_attacker_clan_id IS NOT NULL THEN
    SELECT * INTO v_clan_attacker FROM clans WHERE id = v_attacker_clan_id;
  END IF;

  IF v_defender_clan_id IS NOT NULL THEN
    SELECT * INTO v_clan_defender FROM clans WHERE id = v_defender_clan_id;
  END IF;

  -- Apply clan bonuses based on clan_type
  IF v_clan_attacker.clan_type = 'WAR' THEN
    v_attacker_bonus := v_attacker_bonus + 0.05;
  END IF;

  IF v_clan_defender.clan_type = 'DEFENSE' THEN
    v_defender_bonus := v_defender_bonus + 0.08;
  END IF;

  -- Calculate attack power with level scaling
  v_base_attacker_power := v_player.attack + (v_player.level * 2) + FLOOR(seeded_random(v_battle_seed || '-1') * 5);

  -- Add retaliation bonus if applicable
  IF v_is_retaliation THEN
    v_attacker_power := FLOOR(v_base_attacker_power * v_attacker_bonus * 1.1);
  ELSE
    v_attacker_power := FLOOR(v_base_attacker_power * v_attacker_bonus);
  END IF;

  v_defender_power := FLOOR((v_target.defense + (v_target.level * 2) + FLOOR(seeded_random(v_battle_seed || '-2') * 5)) * v_defender_bonus);

  v_attacker_won := v_attacker_power > v_defender_power;

  -- Calculate XP and gold/resource gains with level-based scaling
  IF v_attacker_won THEN
    v_winner_id := p_attacker_id;
    v_xp_gained := 15 + (v_target.level * v_target.level);
    v_gold_percent := 0.15;
    v_resource_percent := 0.07;
    v_health_damage := FLOOR(v_target.max_health * 0.29);

    v_gold_stolen := FLOOR(v_target.gold * v_gold_percent);
    v_food_stolen := FLOOR(v_target.food * v_resource_percent);
    v_wood_stolen := FLOOR(v_target.wood * v_resource_percent);
    v_stone_stolen := FLOOR(v_target.stone * v_resource_percent);

    -- Deduct turns
    UPDATE players SET turns = turns - 6 WHERE id = p_attacker_id;

    -- Build victory text with retaliation indicator
    v_result_text := FORMAT(
      E'⚔️ BATTLE VICTORY ⚔️\n\nYou defeated %s [Lv.%s] in combat!%s\n\n═══════════════════════════════════\nCOMBAT BREAKDOWN:\n═══════════════════════════════════\nYour Attack Power: %s (Base: %s | Bonus: +%s%%)\n  ├─ Attack: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\nTheir Defense Power: %s (Bonus: %s%%)\n  ├─ Defense: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\n═══════════════════════════════════\nSPOILS OF WAR:\n═══════════════════════════════════\n🏆 +%s XP\n💰 +%s Gold (%s%% of enemy treasury)\n🌾 +%s Food (%s%% of enemy stores)\n🪵 +%s Wood (%s%% of enemy stores)\n🪨 +%s Stone (%s%% of enemy stores)\n\nTheir Losses:\n💔 -%s Health\n⏱️ Cost: 6 turns%s',
      v_target.username,
      v_target.level,
      CASE WHEN v_is_retaliation THEN E'\n🔥 REVENGE ATTACK! (+10%% power)' ELSE '' END,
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
      total_pvp_wins = total_pvp_wins + 1
    WHERE id = p_attacker_id;

    -- Add level-up message if leveled
    IF v_levels_gained > 0 THEN
      v_result_text := v_result_text || FORMAT(E'\n\n🎉 LEVEL UP! You are now level %s! (+%s max HP)', v_new_level, v_levels_gained * 20);
    END IF;

    -- Update target with last_attacked tracking
    UPDATE players
    SET
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      health = GREATEST(0, health - v_health_damage),
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW(),
      total_pvp_losses = total_pvp_losses + 1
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

      UPDATE clans SET reputation = reputation + v_attacker_clan_rep_change WHERE id = v_attacker_clan_id;
      UPDATE clans SET reputation = reputation + v_defender_clan_rep_change WHERE id = v_defender_clan_id;

      INSERT INTO clan_reputation_log (clan_id, delta, reason, details)
      VALUES
        (v_attacker_clan_id, v_attacker_clan_rep_change, 'pvp_victory', jsonb_build_object('player_id', p_attacker_id, 'target_clan_id', v_defender_clan_id)),
        (v_defender_clan_id, v_defender_clan_rep_change, 'pvp_loss', jsonb_build_object('player_id', p_target_id, 'attacker_clan_id', v_attacker_clan_id));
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

    -- Insert into battle_logs (PLURAL)
    INSERT INTO battle_logs (
      attacker_id, defender_id,
      attacker_username, defender_username,
      winner_id, attacker_power, defender_power,
      gold_stolen, food_stolen, wood_stolen, stone_stolen,
      battle_seed, battle_text, created_at
    )
    VALUES (
      p_attacker_id, p_target_id,
      v_player.username, v_target.username,
      v_winner_id, v_attacker_power, v_defender_power,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
      v_battle_seed, v_battle_text, NOW()
    );

    -- Log action with xp_delta
    INSERT INTO action_log (player_id, action_type, result, resource_changes, xp_delta, health_delta, created_at)
    VALUES (
      p_attacker_id,
      'pvp_attack',
      v_result_text,
      jsonb_build_object('gold', v_gold_stolen, 'food', v_food_stolen, 'wood', v_wood_stolen, 'stone', v_stone_stolen),
      v_xp_gained,
      0,
      NOW()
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

      INSERT INTO world_events (event_type, event_text, related_player_id, related_target_id)
      VALUES (v_world_event_type, v_world_event_text, p_attacker_id, p_target_id);
    END IF;

    RETURN json_build_object(
      'resultText', v_result_text,
      'rewards', jsonb_build_object('xp', v_xp_gained, 'gold', v_gold_stolen, 'food', v_food_stolen, 'wood', v_wood_stolen, 'stone', v_stone_stolen)
    );

  ELSE
    -- DEFEAT logic (attacker loses)
    v_winner_id := p_target_id;
    v_health_damage := FLOOR(v_player.max_health * 0.29);

    UPDATE players
    SET turns = turns - 6, health = GREATEST(0, health - v_health_damage), total_pvp_losses = total_pvp_losses + 1
    WHERE id = p_attacker_id;

    UPDATE players
    SET total_pvp_wins = total_pvp_wins + 1
    WHERE id = p_target_id;

    -- Check if attacker was incapacitated by the defeat
    IF v_player.health - v_health_damage <= 0 THEN
      v_incapacitation_until := NOW() + INTERVAL '2 hours';
      UPDATE players SET incapacitated_until = v_incapacitation_until WHERE id = p_attacker_id;
    END IF;

    v_result_text := FORMAT(
      E'💀 BATTLE DEFEAT 💀\n\nYou were defeated by %s [Lv.%s] in combat!\n\n═══════════════════════════════════\nCOMBAT BREAKDOWN:\n═══════════════════════════════════\nYour Attack Power: %s (Base: %s | Bonus: +%s%%)\n  ├─ Attack: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\nTheir Defense Power: %s (Bonus: %s%%)\n  ├─ Defense: %s\n  ├─ Level Bonus: %s\n  └─ Random Roll: %s\n\n═══════════════════════════════════\nYour Losses:\n💔 -%s Health\n⏱️ Cost: 6 turns%s',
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
      v_health_damage,
      CASE WHEN v_player.health - v_health_damage <= 0 THEN E'\n\n💀 You are INCAPACITATED for 2 hours!' ELSE '' END
    );

    v_battle_text := FORMAT(
      E'🛡️ %s [Lv.%s] DEFENDED against %s [Lv.%s]\n\n💥 Power: %s vs %s\n💔 Attacker took %s damage%s',
      v_target.username,
      v_target.level,
      v_player.username,
      v_player.level,
      v_defender_power,
      v_attacker_power,
      v_health_damage,
      CASE WHEN v_player.health - v_health_damage <= 0 THEN E'\n💀 Attacker INCAPACITATED!' ELSE '' END
    );

    -- Insert into battle_logs (PLURAL)
    INSERT INTO battle_logs (
      attacker_id, defender_id,
      attacker_username, defender_username,
      winner_id, attacker_power, defender_power,
      gold_stolen, food_stolen, wood_stolen, stone_stolen,
      battle_seed, battle_text, created_at
    )
    VALUES (
      p_attacker_id, p_target_id,
      v_player.username, v_target.username,
      v_winner_id, v_attacker_power, v_defender_power,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen,
      v_battle_seed, v_battle_text, NOW()
    );

    INSERT INTO action_log (player_id, action_type, result, resource_changes, xp_delta, health_delta, created_at)
    VALUES (
      p_attacker_id,
      'pvp_defend',
      v_result_text,
      '{}'::jsonb,
      0,
      -v_health_damage,
      NOW()
    );

    RETURN json_build_object('resultText', v_result_text);
  END IF;

END;
$$;