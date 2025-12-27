/*
  # Integrate Clan Wars into PvP System

  1. Changes
    - When players from warring clans fight, it counts toward war score
    - War battles grant bonus XP and gold (1.5x multiplier)
    - Kills are tracked in the clan_wars table
    - Battle results logged to clan_war_log
    - War score = kills * 100 + gold stolen

  2. Security
    - No RLS changes needed
    
  3. Mechanics
    - Only active wars count
    - Both attacker and defender clan members can initiate
    - Winner's clan gets +100 score, +1 kill
    - Loser still gets reduced rewards
    - Wars auto-end after 7 days, winner determined by score
*/

-- ============================================================================
-- AUTO-END EXPIRED WARS
-- ============================================================================

CREATE OR REPLACE FUNCTION end_expired_wars()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_war record;
  v_winner_clan_id uuid;
  v_winner_clan record;
  v_loser_clan record;
  v_gold_stolen integer;
BEGIN
  -- Find wars that have been active for 7+ days
  FOR v_war IN
    SELECT *
    FROM clan_wars
    WHERE status = 'active'
      AND started_at + INTERVAL '7 days' <= now()
  LOOP
    -- Determine winner by score
    IF v_war.attacker_score > v_war.defender_score THEN
      v_winner_clan_id := v_war.attacker_clan_id;
    ELSIF v_war.defender_score > v_war.attacker_score THEN
      v_winner_clan_id := v_war.defender_clan_id;
    ELSE
      -- Tie - no winner, no gold transfer
      UPDATE clan_wars
      SET status = 'ended',
          ended_at = now(),
          end_reason = 'victory',
          updated_at = now()
      WHERE id = v_war.id;
      
      INSERT INTO world_events (event_type, description, importance)
      VALUES (
        'clan_war_ended',
        format('⚔️ The war between [%s] and [%s] has ended in a draw!',
          (SELECT name FROM clans WHERE id = v_war.attacker_clan_id),
          (SELECT name FROM clans WHERE id = v_war.defender_clan_id)
        ),
        'medium'
      );
      
      CONTINUE;
    END IF;
    
    -- Get winner and loser clans
    SELECT * INTO v_winner_clan FROM clans WHERE id = v_winner_clan_id FOR UPDATE;
    SELECT * INTO v_loser_clan FROM clans 
    WHERE id = CASE 
      WHEN v_winner_clan_id = v_war.attacker_clan_id THEN v_war.defender_clan_id
      ELSE v_war.attacker_clan_id
    END
    FOR UPDATE;
    
    -- Calculate gold stolen (30% of losing clan's gold, max 10000)
    v_gold_stolen := LEAST(FLOOR(v_loser_clan.gold * 0.30), 10000);
    
    -- Transfer gold
    UPDATE clans SET gold = gold - v_gold_stolen, updated_at = now() WHERE id = v_loser_clan.id;
    UPDATE clans SET gold = gold + v_gold_stolen, updated_at = now() WHERE id = v_winner_clan.id;
    
    -- Update reputation
    UPDATE clans SET reputation = reputation + 200, updated_at = now() WHERE id = v_winner_clan.id;
    UPDATE clans SET reputation = GREATEST(0, reputation - 100), updated_at = now() WHERE id = v_loser_clan.id;
    
    -- End war
    UPDATE clan_wars
    SET status = 'ended',
        ended_at = now(),
        winner_clan_id = v_winner_clan_id,
        end_reason = 'victory',
        updated_at = now()
    WHERE id = v_war.id;
    
    -- Log to world events
    INSERT INTO world_events (event_type, description, importance)
    VALUES (
      'clan_war_ended',
      format('🏆 [%s] has won the war against [%s]! Score: %s vs %s. %s gold claimed!',
        v_winner_clan.name,
        v_loser_clan.name,
        CASE WHEN v_winner_clan_id = v_war.attacker_clan_id THEN v_war.attacker_score ELSE v_war.defender_score END,
        CASE WHEN v_winner_clan_id = v_war.attacker_clan_id THEN v_war.defender_score ELSE v_war.attacker_score END,
        v_gold_stolen
      ),
      'high'
    );
  END LOOP;
END;
$$;

-- ============================================================================
-- MODIFIED PVP ACTION TO INCLUDE WAR TRACKING
-- ============================================================================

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
  -- Check for expired wars first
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

  -- Check if clans are at war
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

  -- Amplify level difference impact
  v_attacker_power := v_attacker_power * (1 + (v_attacker.level - v_defender.level) * 0.15);
  v_defender_power := v_defender_power * (1 + (v_defender.level - v_attacker.level) * 0.15);

  v_attacker_wins := v_attacker_power > v_defender_power;

  IF v_attacker_wins THEN
    v_damage := GREATEST(1, FLOOR(v_defender.max_health * (0.20 + (random() * 0.15))));
    v_xp_gained := FLOOR((30 + (v_defender.level * 8)) * POWER(1.08, v_defender.level - v_attacker.level));
    v_gold_gained := FLOOR((25 + (v_defender.level * 12)) * LEAST(2.0, v_defender.gold::NUMERIC / GREATEST(1, v_attacker.gold)));
    
    -- Apply war bonus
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
    
    -- Update war stats if this is a war battle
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
      
      -- Log to clan war log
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
    
    -- Update war stats if this is a war battle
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
      
      -- Log to clan war log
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
    xp_delta
  )
  VALUES (
    attacker_uuid,
    'pvp_attack',
    v_result_text,
    format('Attacked %s', v_defender.username),
    v_attacker_wins,
    1,
    v_gold_gained,
    v_xp_gained
  )
  RETURNING id INTO v_log_id;

  IF v_attacker_wins AND (v_gold_gained >= 100 OR v_is_incapacitated OR v_is_war_battle) THEN
    INSERT INTO world_events (event_type, description, importance)
    VALUES (
      'pvp',
      format('%s%s defeated %s in combat%s!',
        CASE WHEN v_is_war_battle THEN '⚔️ [WAR] ' ELSE '' END,
        v_attacker.username,
        v_defender.username,
        CASE WHEN v_is_incapacitated THEN ' and left them incapacitated' ELSE '' END
      ),
      CASE WHEN v_is_war_battle THEN 'high' ELSE 'low' END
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
