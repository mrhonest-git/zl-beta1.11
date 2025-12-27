/*
  # Fix clan_pay_upkeep_advance Function

  ## Overview
  Fixes the clan_pay_upkeep_advance function to correctly query clan membership
  from clan_members table instead of trying to access non-existent clan_id field
  on players table.
  
  ## Changes
  - Query clan_id from clan_members table
  - Follow same pattern as clan_donate_gold function
  
  ## Security
  - No security changes, maintains existing permissions
*/

DROP FUNCTION IF EXISTS clan_pay_upkeep_advance(uuid);

CREATE OR REPLACE FUNCTION clan_pay_upkeep_advance(p_player_id UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id UUID;
  v_player_gold INTEGER;
  v_player_name TEXT;
  v_upkeep_cost INTEGER := 10;
  v_clan_name TEXT;
BEGIN
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  SELECT gold, username INTO v_player_gold, v_player_name
  FROM players
  WHERE id = p_player_id;

  IF v_player_gold < v_upkeep_cost THEN
    RETURN json_build_object('success', false, 'message', format('Not enough gold. You need %s gold to pay upkeep.', v_upkeep_cost));
  END IF;

  SELECT name INTO v_clan_name FROM clans WHERE id = v_clan_id;

  UPDATE players
  SET gold = gold - v_upkeep_cost,
      updated_at = NOW()
  WHERE id = p_player_id;

  UPDATE clans
  SET gold = gold + v_upkeep_cost,
      last_upkeep_check = NOW()
  WHERE id = v_clan_id;

  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (
    v_clan_id,
    'upkeep_advance_payment',
    format('%s paid upkeep in advance (%s gold). Next payment due in 24 hours.', v_player_name, v_upkeep_cost)
  );

  RETURN json_build_object(
    'success', true,
    'message', format('Payment successful! You paid %s gold for clan upkeep. Next payment due in 24 hours.', v_upkeep_cost)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION clan_pay_upkeep_advance(uuid) TO authenticated;