/*
  # New Player Protection System

  1. Protection Rules
    - Players are protected if level < 5 OR account age < 72 hours
    - Protected players cannot initiate PvP attacks
    - Protected players can be attacked, but losses are reduced by 80%
    - PvP gains against protected players are reduced by 80%

  2. Functions
    - `is_player_protected(player_uuid)` - Check if player has protection
    - `get_protection_expires_at(player_uuid)` - Get protection expiry timestamp

  3. Changes to PvP
    - Check attacker protection before allowing attack
    - Apply 80% reduction to loot when attacking protected players
    - Apply 80% reduction to losses when protected player is attacked
    - Add protection status to logs

  4. Security
    - All checks are server-side
    - Protection status calculated in real-time
*/

-- ============================================================================
-- HELPER: Check if player is protected
-- ============================================================================
CREATE OR REPLACE FUNCTION is_player_protected(p_player_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_account_age interval;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  IF v_player IS NULL THEN
    RETURN false;
  END IF;
  
  -- Protected if level < 5
  IF v_player.level < 5 THEN
    RETURN true;
  END IF;
  
  -- Protected if account age < 72 hours
  v_account_age := NOW() - v_player.created_at;
  IF v_account_age < INTERVAL '72 hours' THEN
    RETURN true;
  END IF;
  
  RETURN false;
END;
$$;

-- ============================================================================
-- HELPER: Get protection expiry timestamp
-- ============================================================================
CREATE OR REPLACE FUNCTION get_protection_expires_at(p_player_id uuid)
RETURNS timestamp with time zone
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
  v_account_expiry timestamp with time zone;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  IF v_player IS NULL THEN
    RETURN NULL;
  END IF;
  
  -- Calculate when account will be 72 hours old
  v_account_expiry := v_player.created_at + INTERVAL '72 hours';
  
  -- If already level 5+, protection only depends on account age
  IF v_player.level >= 5 THEN
    IF NOW() >= v_account_expiry THEN
      RETURN NULL; -- No longer protected
    ELSE
      RETURN v_account_expiry;
    END IF;
  END IF;
  
  -- If under level 5, return the later of the two conditions
  -- (level 5 requirement is manual, so we return account age expiry)
  IF NOW() >= v_account_expiry THEN
    RETURN NULL; -- Protection will end when they reach level 5
  ELSE
    RETURN v_account_expiry;
  END IF;
END;
$$;

-- ============================================================================
-- UPDATE: PvP with Protection
-- ============================================================================
DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

CREATE FUNCTION action_pvp_attack(p_attacker_id uuid, p_defender_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_attacker record;
  v_defender record;
  v_attacker_protected boolean;
  v_defender_protected boolean;
  v_protection_modifier numeric := 1.0;
  v_attacker_power numeric;
  v_defender_power numeric;
  v_success boolean;
  v_gold_stolen integer := 0;
  v_resource_stolen integer := 0;
  v_resource_type text;
  v_loss_reduction numeric;
  v_attacker_damage integer;
  v_defender_damage integer;
  v_result_text text;
  v_log_id bigint;
  v_upkeep_msg text;
  v_food_delta integer := 0;
  v_wood_delta integer := 0;
  v_stone_delta integer := 0;
  v_random_roll integer;
  v_protection_note text := '';
BEGIN
  -- Check protection status
  v_attacker_protected := is_player_protected(p_attacker_id);
  v_defender_protected := is_player_protected(p_defender_id);

  -- Protected players cannot initiate attacks
  IF v_attacker_protected THEN
    RAISE EXCEPTION 'You are under New Player Protection and cannot attack other players. Protection ends at level 5 or after 72 hours.';
  END IF;

  -- Apply regen and upkeep
  PERFORM apply_turn_and_hp_regen(p_attacker_id);
  v_upkeep_msg := apply_daily_upkeep(p_attacker_id);

  -- Get player states
  SELECT * INTO v_attacker FROM players WHERE id = p_attacker_id FOR UPDATE;
  SELECT * INTO v_defender FROM players WHERE id = p_defender_id FOR UPDATE;

  -- Validate resources
  IF v_attacker.turns < 6 THEN
    RAISE EXCEPTION 'Insufficient turns (need 6, have %)', v_attacker.turns;
  END IF;
  IF v_attacker.food < 4 THEN
    RAISE EXCEPTION 'Insufficient food (need 4, have %)', v_attacker.food;
  END IF;
  IF v_defender.health <= 0 THEN
    RAISE EXCEPTION 'Target is defeated (0 HP)';
  END IF;

  -- Apply protection modifier (80% reduction in gains/losses)
  IF v_defender_protected THEN
    v_protection_modifier := 0.2; -- Only 20% of normal loot
    v_protection_note := E'\n\n*** NEW PLAYER PROTECTION: Target is protected, gains reduced by 80% ***';
  END IF;

  -- Calculate combat power with god bonuses
  v_attacker_power := v_attacker.attack * (1 + RANDOM() * 0.3) * 
    CASE v_attacker.faction WHEN 'Hades' THEN 1.15 ELSE 1.0 END;
  v_defender_power := v_defender.defense * (1 + RANDOM() * 0.3) *
    CASE v_defender.faction WHEN 'Poseidon' THEN 1.1 ELSE 1.0 END;

  v_success := v_attacker_power > v_defender_power;

  -- Calculate damage
  v_attacker_damage := FLOOR(5 + v_defender.attack * 0.3 + RANDOM() * 8);
  v_defender_damage := FLOOR(8 + v_attacker.attack * 0.5 + RANDOM() * 12);

  -- Apply protection to defender's damage taken
  IF v_defender_protected THEN
    v_defender_damage := FLOOR(v_defender_damage * 0.2); -- 80% reduction
  END IF;

  IF v_success THEN
    -- Get defender's loss reduction from walls
    v_loss_reduction := get_loss_reduction(p_defender_id);

    -- Calculate loot: 8-15% of gold
    v_gold_stolen := FLOOR(v_defender.gold * (0.08 + RANDOM() * 0.07));
    v_gold_stolen := FLOOR(v_gold_stolen * (1 - v_loss_reduction) * v_protection_modifier);

    -- Steal 5-12% of one random resource (weighted toward food)
    v_random_roll := FLOOR(RANDOM() * 10);
    IF v_random_roll <= 4 THEN
      v_resource_type := 'food';
    ELSIF v_random_roll <= 7 THEN
      v_resource_type := 'wood';
    ELSE
      v_resource_type := 'stone';
    END IF;

    v_resource_stolen := CASE v_resource_type
      WHEN 'food' THEN FLOOR(v_defender.food * (0.05 + RANDOM() * 0.07))
      WHEN 'wood' THEN FLOOR(v_defender.wood * (0.05 + RANDOM() * 0.07))
      WHEN 'stone' THEN FLOOR(v_defender.stone * (0.05 + RANDOM() * 0.07))
    END;
    v_resource_stolen := FLOOR(v_resource_stolen * (1 - v_loss_reduction) * v_protection_modifier);

    -- Set deltas
    IF v_resource_type = 'food' THEN v_food_delta := v_resource_stolen;
    ELSIF v_resource_type = 'wood' THEN v_wood_delta := v_resource_stolen;
    ELSIF v_resource_type = 'stone' THEN v_stone_delta := v_resource_stolen;
    END IF;

    v_result_text := format(
      'VICTORY! You defeated %s in combat!%sPlunder: +%s gold, +%s %s%sDamage: You took %s damage, %s took %s damage%s%s',
      v_defender.username,
      E'\n\n',
      v_gold_stolen,
      v_resource_stolen,
      v_resource_type,
      E'\n\n',
      v_attacker_damage,
      v_defender.username,
      v_defender_damage,
      CASE WHEN v_loss_reduction > 0 THEN 
        format(E'\n\n%s'' walls reduced losses by %s%%', v_defender.username, FLOOR(v_loss_reduction * 100))
      ELSE '' END,
      v_protection_note
    );

    -- Update attacker
    UPDATE players
    SET 
      turns = turns - 6,
      food = food - 4 + v_food_delta,
      wood = wood + v_wood_delta,
      stone = stone + v_stone_delta,
      gold = gold + v_gold_stolen,
      health = GREATEST(health - v_attacker_damage, 1)
    WHERE id = p_attacker_id;

    -- Update defender
    UPDATE players
    SET 
      food = GREATEST(food - v_food_delta, 0),
      wood = GREATEST(wood - v_wood_delta, 0),
      stone = GREATEST(stone - v_stone_delta, 0),
      gold = GREATEST(gold - v_gold_stolen, 0),
      health = GREATEST(health - v_defender_damage, 1)
    WHERE id = p_defender_id;

  ELSE
    -- Attacker loses
    v_result_text := format(
      'DEFEAT! %s defended successfully!%sYou gained nothing and took %s damage.%s%s took %s damage defending.%s',
      v_defender.username,
      E'\n\n',
      v_attacker_damage,
      E'\n\n',
      v_defender.username,
      v_defender_damage,
      v_protection_note
    );

    -- Update attacker (only costs)
    UPDATE players
    SET 
      turns = turns - 6,
      food = food - 4,
      health = GREATEST(health - v_attacker_damage, 1)
    WHERE id = p_attacker_id;

    -- Update defender (damage only)
    UPDATE players
    SET 
      health = GREATEST(health - v_defender_damage, 1)
    WHERE id = p_defender_id;
  END IF;

  -- Log attacker action with protection status
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_attacker_id, 'pvp_attack', 6,
    CASE WHEN v_success THEN v_gold_stolen ELSE 0 END,
    -4 + v_food_delta,
    v_wood_delta,
    v_stone_delta,
    -v_attacker_damage,
    v_result_text, 
    format('Attacked %s%s', v_defender.username, CASE WHEN v_defender_protected THEN ' [PROTECTED]' ELSE '' END),
    v_success
  ) RETURNING id INTO v_log_id;

  -- Log defender action with protection status
  INSERT INTO action_logs (
    player_id, action_type, turns_spent,
    gold_delta, food_delta, wood_delta, stone_delta, hp_delta,
    result_text, details_text, success
  ) VALUES (
    p_defender_id, 'pvp_defend', 0,
    CASE WHEN v_success THEN -v_gold_stolen ELSE 0 END,
    CASE WHEN v_success THEN -v_food_delta ELSE 0 END,
    CASE WHEN v_success THEN -v_wood_delta ELSE 0 END,
    CASE WHEN v_success THEN -v_stone_delta ELSE 0 END,
    -v_defender_damage,
    format('%s by %s%s', CASE WHEN v_success THEN 'Defeated' ELSE 'Successfully defended against' END, v_attacker.username, CASE WHEN v_defender_protected THEN ' [PROTECTED - reduced losses]' ELSE '' END),
    format('Defended against %s', v_attacker.username),
    NOT v_success
  );

  -- Return result
  SELECT * INTO v_attacker FROM players WHERE id = p_attacker_id;
  
  RETURN jsonb_build_object(
    'success', v_success,
    'player', row_to_json(v_attacker),
    'resultText', COALESCE(v_upkeep_msg || E'\n\n', '') || v_result_text,
    'logId', v_log_id,
    'defenderProtected', v_defender_protected
  );
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION is_player_protected(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION get_protection_expires_at(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION action_pvp_attack(uuid, uuid) TO authenticated;