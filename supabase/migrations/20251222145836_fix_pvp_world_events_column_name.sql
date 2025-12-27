/*
  # Fix PvP World Events Column Name

  ## Overview
  Corrects the action_pvp_attack function to use the correct column name (public_text instead of description)
  when inserting world events.

  ## Changes
  - Updates INSERT statement to use `public_text` column
  - Adds related_player_id and related_target_id for better tracking
  - Maintains the same logic: only log incapacitations and war battles

  ## Security
  - No security changes, maintains existing RLS policies
*/

DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

CREATE FUNCTION action_pvp_attack(attacker_uuid UUID, defender_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_attacker players;
  v_defender players;
  v_attacker_power NUMERIC;
  v_defender_power NUMERIC;
  v_attacker_wins BOOLEAN;
  v_damage INTEGER;
  v_xp_gained INTEGER := 0;
  v_gold_gained INTEGER := 0;
  v_result_text TEXT;
  v_defender_health_after INTEGER;
  v_level_up_result JSON;
  v_attacker_new_level INTEGER;
  v_attacker_new_xp INTEGER;
  v_levels_gained INTEGER;
  v_log_id UUID;
  v_reputation_change INTEGER := 0;
  v_attacker_clan_id UUID;
  v_defender_clan_id UUID;
  v_battle_seed NUMERIC;
  v_is_incapacitated BOOLEAN := false;
  v_active_war record;
  v_is_war_battle BOOLEAN := false;
  v_war_bonus NUMERIC := 1.0;
  v_attacker_is_attacker_clan BOOLEAN;
BEGIN
  PERFORM end_expired_wars();

  SELECT * INTO v_attacker FROM apply_turn_regen(attacker_uuid);
  SELECT * INTO v_defender FROM apply_turn_regen(defender_uuid);

  IF v_attacker IS NULL THEN
    RETURN json_build_object('error', 'Attacker not found');
  END IF;

  IF v_defender IS NULL THEN
    RETURN json_build_object('error', 'Defender not found');
  END IF;

  IF v_attacker.id = v_defender.id THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
  END IF;

  IF v_attacker.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;

  IF v_attacker.health <= 0 THEN
    RETURN json_build_object('error', 'You are incapacitated and cannot attack');
  END IF;

  IF v_defender.health <= 0 THEN
    RETURN json_build_object('error', 'Target is already incapacitated');
  END IF;

  v_attacker_clan_id := v_attacker.clan_id;
  v_defender_clan_id := v_defender.clan_id;

  IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL THEN
    SELECT * INTO v_active_war
    FROM clan_wars
    WHERE status = 'active'
      AND (
        (attacker_clan_id = v_attacker_clan_id AND defender_clan_id = v_defender_clan_id)
        OR
        (attacker_clan_id = v_defender_clan_id AND defender_clan_id = v_attacker_clan_id)
      )
    LIMIT 1;

    IF FOUND THEN
      v_is_war_battle := true;
      v_war_bonus := 1.5;
      v_attacker_is_attacker_clan := (v_active_war.attacker_clan_id = v_attacker_clan_id);
    END IF;
  END IF;

  v_battle_seed := random();
  v_attacker_power := v_attacker.attack * (0.8 + (v_battle_seed * 0.4));
  v_defender_power := v_defender.defense * (0.8 + ((1 - v_battle_seed) * 0.4));

  v_attacker_power := v_attacker_power * (1 + (v_attacker.level - v_defender.level) * 0.15);
  v_defender_power := v_defender_power * (1 + (v_defender.level - v_attacker.level) * 0.15);

  v_attacker_wins := v_attacker_power > v_defender_power;

  IF v_attacker_wins THEN
    v_damage := GREATEST(1, FLOOR(v_defender.max_health * (0.20 + (random() * 0.15))));
    v_xp_gained := FLOOR((30 + (v_defender.level * 8)) * POWER(1.08, v_defender.level - v_attacker.level));
    v_gold_gained := FLOOR((25 + (v_defender.level * 12)) * LEAST(2.0, v_defender.gold::NUMERIC / GREATEST(1, v_attacker.gold)));

    IF v_is_war_battle THEN
      v_xp_gained := FLOOR(v_xp_gained * v_war_bonus);
      v_gold_gained := FLOOR(v_gold_gained * v_war_bonus);
    END IF;

    v_gold_gained := LEAST(v_gold_gained, v_defender.gold);

    v_defender_health_after := GREATEST(0, v_defender.health - v_damage);
    v_is_incapacitated := (v_defender_health_after = 0);

    UPDATE players
    SET
      health = v_defender_health_after,
      gold = gold - v_gold_gained,
      incapacitated_until = CASE
        WHEN v_defender_health_after = 0 THEN now() + INTERVAL '2 hours'
        ELSE incapacitated_until
      END,
      updated_at = NOW()
    WHERE id = defender_uuid;

    v_result_text := format(
      E'⚔️ VICTORY!\n\n' ||
      'Your strike was true! You dealt %s damage to %s.\n\n' ||
      '💰 Plundered: %s gold\n' ||
      '⭐ Gained: %s XP%s%s',
      v_damage,
      v_defender.username,
      v_gold_gained,
      v_xp_gained,
      CASE WHEN v_is_incapacitated THEN E'\n\n🏥 Your opponent has been incapacitated for 2 hours!' ELSE '' END,
      CASE WHEN v_is_war_battle THEN E'\n\n⚔️ WAR BONUS: +50% rewards!' ELSE '' END
    );

    IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL AND v_attacker_clan_id != v_defender_clan_id THEN
      v_reputation_change := 5;
      UPDATE clans SET reputation = reputation + v_reputation_change, updated_at = now()
      WHERE id = v_attacker_clan_id;

      UPDATE clans SET reputation = GREATEST(0, reputation - 3), updated_at = now()
      WHERE id = v_defender_clan_id;
    END IF;

    IF v_is_war_battle THEN
      IF v_attacker_is_attacker_clan THEN
        UPDATE clan_wars
        SET attacker_kills = attacker_kills + 1,
            attacker_score = attacker_score + 100 + v_gold_gained,
            updated_at = now()
        WHERE id = v_active_war.id;
      ELSE
        UPDATE clan_wars
        SET defender_kills = defender_kills + 1,
            defender_score = defender_score + 100 + v_gold_gained,
            updated_at = now()
        WHERE id = v_active_war.id;
      END IF;

      INSERT INTO clan_war_log (
        war_id,
        attacker_id,
        defender_id,
        attacker_clan_id,
        defender_clan_id,
        winner_id,
        damage_dealt,
        xp_gained,
        gold_gained
      )
      VALUES (
        v_active_war.id,
        attacker_uuid,
        defender_uuid,
        v_attacker_clan_id,
        v_defender_clan_id,
        attacker_uuid,
        v_damage,
        v_xp_gained,
        v_gold_gained
      );
    END IF;

  ELSE
    v_damage := GREATEST(1, FLOOR(v_attacker.max_health * (0.08 + (random() * 0.07))));
    v_xp_gained := FLOOR(8 + (v_defender.level * 2));

    IF v_is_war_battle THEN
      v_xp_gained := FLOOR(v_xp_gained * v_war_bonus);
    END IF;

    UPDATE players
    SET
      health = GREATEST(0, health - v_damage),
      updated_at = NOW()
    WHERE id = attacker_uuid;

    v_result_text := format(
      E'💥 DEFEAT!\n\n' ||
      '%s countered your attack! You took %s damage.\n\n' ||
      '⭐ Gained: %s XP (consolation)%s',
      v_defender.username,
      v_damage,
      v_xp_gained,
      CASE WHEN v_is_war_battle THEN E'\n\n⚔️ WAR BONUS: +50% XP!' ELSE '' END
    );

    IF v_attacker_clan_id IS NOT NULL AND v_defender_clan_id IS NOT NULL AND v_attacker_clan_id != v_defender_clan_id THEN
      v_reputation_change := -2;
      UPDATE clans SET reputation = GREATEST(0, reputation + v_reputation_change), updated_at = now()
      WHERE id = v_attacker_clan_id;

      UPDATE clans SET reputation = reputation + 2, updated_at = now()
      WHERE id = v_defender_clan_id;
    END IF;

    IF v_is_war_battle THEN
      IF v_attacker_is_attacker_clan THEN
        UPDATE clan_wars
        SET defender_kills = defender_kills + 1,
            defender_score = defender_score + 50,
            updated_at = now()
        WHERE id = v_active_war.id;
      ELSE
        UPDATE clan_wars
        SET attacker_kills = attacker_kills + 1,
            attacker_score = attacker_score + 50,
            updated_at = now()
        WHERE id = v_active_war.id;
      END IF;

      INSERT INTO clan_war_log (
        war_id,
        attacker_id,
        defender_id,
        attacker_clan_id,
        defender_clan_id,
        winner_id,
        damage_dealt,
        xp_gained,
        gold_gained
      )
      VALUES (
        v_active_war.id,
        attacker_uuid,
        defender_uuid,
        v_attacker_clan_id,
        v_defender_clan_id,
        defender_uuid,
        v_damage,
        v_xp_gained,
        0
      );
    END IF;
  END IF;

  v_level_up_result := calculate_level_up(v_attacker.xp + v_xp_gained, v_attacker.level);
  v_attacker_new_level := (v_level_up_result->>'level')::INTEGER;
  v_attacker_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_attacker_new_level - v_attacker.level;

  UPDATE players
  SET
    xp = v_attacker_new_xp,
    level = v_attacker_new_level,
    gold = gold + v_gold_gained,
    max_health = CASE WHEN v_levels_gained > 0 THEN max_health + (v_levels_gained * 10) ELSE max_health END,
    health = CASE WHEN v_levels_gained > 0 THEN LEAST(health + (v_levels_gained * 10), max_health + (v_levels_gained * 10)) ELSE health END,
    attack = CASE WHEN v_levels_gained > 0 THEN attack + v_levels_gained ELSE attack END,
    defense = CASE WHEN v_levels_gained > 0 THEN defense + v_levels_gained ELSE defense END,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = attacker_uuid;

  INSERT INTO action_logs (
    player_id,
    action_type,
    result_text,
    details_text,
    success,
    turns_spent,
    gold_delta,
    xp_delta,
    health_delta
  )
  VALUES (
    attacker_uuid,
    'pvp_attack',
    v_result_text,
    format('Attacked %s', v_defender.username),
    v_attacker_wins,
    1,
    v_gold_gained,
    v_xp_gained,
    CASE WHEN v_attacker_wins THEN 0 ELSE -v_damage END
  )
  RETURNING id INTO v_log_id;

  -- Only log incapacitations and war battles to world events
  IF v_attacker_wins AND (v_is_incapacitated OR v_is_war_battle) THEN
    INSERT INTO world_events (
      event_type,
      public_text,
      related_player_id,
      related_target_id
    )
    VALUES (
      'pvp',
      format('%s%s defeated %s in combat%s!',
        CASE WHEN v_is_war_battle THEN '⚔️ [WAR] ' ELSE '' END,
        v_attacker.username,
        v_defender.username,
        CASE WHEN v_is_incapacitated THEN ' and left them incapacitated' ELSE '' END
      ),
      attacker_uuid,
      defender_uuid
    );
  END IF;

  SELECT * INTO v_attacker FROM players WHERE id = attacker_uuid;

  RETURN json_build_object(
    'success', v_attacker_wins,
    'message', v_result_text,
    'damage', v_damage,
    'xp_gained', v_xp_gained,
    'gold_gained', v_gold_gained,
    'new_level', v_attacker_new_level,
    'new_xp', v_attacker_new_xp,
    'levels_gained', v_levels_gained,
    'defender_health', v_defender_health_after,
    'reputation_change', v_reputation_change,
    'is_war_battle', v_is_war_battle,
    'log_id', v_log_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, pg_temp;

GRANT EXECUTE ON FUNCTION action_pvp_attack(uuid, uuid) TO authenticated;
