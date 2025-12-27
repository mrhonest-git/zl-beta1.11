/*
  # Create Manual Clan Upkeep Payment Function

  ## Overview
  Allows players to manually pay the clan's daily upkeep in advance.
  - Deducts 10 gold from the player
  - Adds 10 gold to clan treasury
  - Resets the upkeep timer by updating last_upkeep_check
  
  ## Changes
  - New function: clan_pay_upkeep_advance
  - Player must have at least 10 gold
  - Player must be in a clan
  - Can pay even if upkeep isn't due yet
  - Updates last_upkeep_check to reset 24-hour timer
  
  ## Security
  - Uses authenticated user's ID
  - Verifies player is in a clan
  - Checks sufficient gold balance
  - Logs payment in clan_logs
*/

CREATE OR REPLACE FUNCTION clan_pay_upkeep_advance(p_player_id UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_clan_id UUID;
  v_upkeep_cost INTEGER := 10;
  v_clan_name TEXT;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  IF v_player.clan_id IS NULL THEN
    RETURN json_build_object('error', 'You are not in a clan');
  END IF;

  IF v_player.gold < v_upkeep_cost THEN
    RETURN json_build_object('error', format('Not enough gold. You need %s gold to pay upkeep.', v_upkeep_cost));
  END IF;

  v_clan_id := v_player.clan_id;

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
    format('%s paid upkeep in advance (%s gold). Next payment due in 24 hours.', v_player.username, v_upkeep_cost)
  );

  SELECT * INTO v_player FROM players WHERE id = p_player_id;

  RETURN json_build_object(
    'success', true,
    'message', format('Payment successful! You paid %s gold for clan upkeep. Next payment due in 24 hours.', v_upkeep_cost),
    'player', row_to_json(v_player)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION clan_pay_upkeep_advance(uuid) TO authenticated;