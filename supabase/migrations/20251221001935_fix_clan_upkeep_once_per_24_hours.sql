/*
  # Fix Clan Upkeep to Only Allow Payment Once Per 24 Hours

  ## Overview
  Updates clan_pay_upkeep_advance function to only allow upkeep payment once every 24 hours.
  
  ## Changes
  - Check if 24 hours have passed since last_upkeep_check
  - Return error if payment already made in last 24 hours
  - Update language to remove "in advance" terminology
  - Show time remaining until next payment is due
  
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
  v_last_upkeep_check TIMESTAMPTZ;
  v_hours_remaining INTEGER;
BEGIN
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  SELECT last_upkeep_check, name INTO v_last_upkeep_check, v_clan_name
  FROM clans
  WHERE id = v_clan_id;

  -- Check if 24 hours have passed since last upkeep payment
  IF v_last_upkeep_check IS NOT NULL AND v_last_upkeep_check > NOW() - INTERVAL '24 hours' THEN
    v_hours_remaining := CEIL(EXTRACT(EPOCH FROM (v_last_upkeep_check + INTERVAL '24 hours' - NOW())) / 3600);
    RETURN json_build_object(
      'success', false, 
      'message', format('Upkeep already paid. Next payment due in %s hours.', v_hours_remaining)
    );
  END IF;

  SELECT gold, username INTO v_player_gold, v_player_name
  FROM players
  WHERE id = p_player_id;

  IF v_player_gold < v_upkeep_cost THEN
    RETURN json_build_object('success', false, 'message', format('Not enough gold. You need %s gold to pay upkeep.', v_upkeep_cost));
  END IF;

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
    'upkeep_payment',
    format('%s paid clan upkeep (%s gold).', v_player_name, v_upkeep_cost)
  );

  RETURN json_build_object(
    'success', true,
    'message', format('Payment successful! You paid %s gold for clan upkeep.', v_upkeep_cost)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION clan_pay_upkeep_advance(uuid) TO authenticated;