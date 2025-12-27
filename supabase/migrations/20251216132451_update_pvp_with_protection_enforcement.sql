/*
  # Update PvP Attack to Enforce New Player Protection

  1. Changes
    - Check if attacker is protected: blocked from attacking
    - Check if defender is protected: apply 80% reduction to losses/gains
    - Update battle text to indicate protected status
    - Call check_and_log_protection_end for both players

  2. Protection Rules
    - Protected players CANNOT initiate attacks
    - If a protected player is attacked:
      - Their losses are reduced by 80%
      - Attacker's gains are reduced by 80%

  3. Security
    - All protection logic is server-side
    - Cannot be bypassed by client
*/

-- Drop and recreate function with protection enforcement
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
  v_gold_stolen INTEGER := 0;
  v_food_stolen INTEGER := 0;
  v_wood_stolen INTEGER := 0;
  v_stone_stolen INTEGER := 0;
  v_attacker_health_lost INTEGER := 0;
  v_battle_text TEXT;
  v_result_text TEXT;
  v_log_id UUID;
  v_battle_log_id UUID;
  v_final_health INTEGER;
BEGIN
  -- Check self-attack
  IF p_attacker_id = p_defender_id THEN
    RETURN json_build_object('error', 'You cannot attack yourself');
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
  
  -- Check defender protection status
  SELECT * INTO v_defender_protection
  FROM get_protection_status(p_defender_id);
  
  -- If defender is protected, reduce gains/losses by 80%
  IF v_defender_protection.is_protected THEN
    v_protection_modifier := 0.2;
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
  
  -- Calculate combat power (with retaliation bonus)
  v_base_attacker_power := v_player.attack + v_player.level + FLOOR(seeded_random(v_battle_seed) * 10);
  v_attacker_power := FLOOR(v_base_attacker_power * (1 + v_retaliation_bonus));
  v_defender_power := v_target.defense + v_target.level + FLOOR(seeded_random(v_battle_seed || 'def') * 10);
  
  -- Determine victor
  v_is_victory := v_attacker_power > v_defender_power;
  v_winner_id := CASE WHEN v_is_victory THEN p_attacker_id ELSE p_defender_id END;
  
  IF v_is_victory THEN
    -- Calculate loot (with protection modifier)
    v_gold_stolen := FLOOR(v_target.gold * 0.1 * v_protection_modifier);
    v_food_stolen := FLOOR(v_target.food * 0.05 * v_protection_modifier);
    v_wood_stolen := FLOOR(v_target.wood * 0.05 * v_protection_modifier);
    v_stone_stolen := FLOOR(v_target.stone * 0.05 * v_protection_modifier);
    
    v_battle_text := format(
      '%s launched %s attack on %s%s! With %s attack power against %s defense, %s emerged victorious! Plundered: %s gold, %s food, %s wood, %s stone.',
      v_player.username,
      CASE WHEN v_is_retaliation THEN 'a REVENGE' ELSE 'a surprise' END,
      v_target.username,
      CASE WHEN v_defender_protection.is_protected THEN ' (under divine protection)' ELSE '' END,
      v_attacker_power, 
      v_defender_power, 
      v_player.username,
      v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen
    );
    
    -- Update attacker (winner)
    UPDATE players
    SET 
      gold = gold + v_gold_stolen,
      food = food + v_food_stolen,
      wood = wood + v_wood_stolen,
      stone = stone + v_stone_stolen,
      turns = turns - 6,
      updated_at = NOW()
    WHERE id = p_attacker_id;
    
    -- Update defender (loser) - loses resources AND gets tracked for retaliation
    UPDATE players
    SET 
      gold = GREATEST(0, gold - v_gold_stolen),
      food = GREATEST(0, food - v_food_stolen),
      wood = GREATEST(0, wood - v_wood_stolen),
      stone = GREATEST(0, stone - v_stone_stolen),
      last_attacked_by = p_attacker_id,
      last_attacked_at = NOW()
    WHERE id = p_defender_id;
  ELSE
    -- Attacker loses: take 1-2 health damage
    v_attacker_health_lost := FLOOR(1 + (random() * 2))::INTEGER;
    
    v_battle_text := format(
      '%s attacked %s%s, but %s''s defenses held strong! With only %s attack power against %s defense, the assault was repelled. %s retreated wounded, losing %s health.',
      v_player.username, 
      v_target.username,
      CASE WHEN v_defender_protection.is_protected THEN ' (under divine protection)' ELSE '' END,
      v_target.username, 
      v_attacker_power, 
      v_defender_power, 
      v_player.username,
      v_attacker_health_lost
    );
    
    -- Calculate final health (can go to 0)
    v_final_health := GREATEST(0, v_player.health - v_attacker_health_lost);
    
    -- Update attacker (lose turns AND health, can reach 0)
    UPDATE players
    SET 
      turns = turns - 6,
      health = v_final_health,
      updated_at = NOW()
    WHERE id = p_attacker_id;

    -- Check for incapacitation
    IF v_final_health = 0 THEN
      v_battle_text := v_battle_text || format(' %s was grievously wounded and collapsed unconscious.', v_player.username);
      
      -- Generate world event for incapacitation
      PERFORM write_world_event(
        'player_incapacitated',
        format('%s has been incapacitated in battle against %s. They lie wounded on the battlefield.', 
          v_player.username, v_target.username),
        p_attacker_id,
        json_build_object('attacker', v_player.username, 'defender', v_target.username)
      );
    END IF;
  END IF;
  
  -- Create battle log with battle_seed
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
  
  -- Log action for attacker
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_attacker_id, 'pvp_attack', 6,
    v_gold_stolen, v_food_stolen, v_wood_stolen, v_stone_stolen, -v_attacker_health_lost,
    v_battle_text, 
    format('PvP attack on %s (Victory: %s)', v_target.username, v_is_victory),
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
      'healthLost', v_attacker_health_lost,
      'battleLogId', v_battle_log_id,
      'defenderProtected', v_defender_protection.is_protected,
      'spoils', json_build_object(
        'gold', v_gold_stolen,
        'food', v_food_stolen,
        'wood', v_wood_stolen,
        'stone', v_stone_stolen
      )
    )
  );
END;
$$;

GRANT EXECUTE ON FUNCTION action_pvp_attack(uuid, uuid) TO authenticated;