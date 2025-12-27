/*
  # Fix Clan Donate Gold Function - Username Column

  1. Changes
    - Fix clan_donate_gold function to use 'username' instead of 'name'
    - The players table only has a 'username' column, not 'name'
    - This fixes the error: "column 'name' does not exist"

  2. Security
    - No security changes, maintains existing permissions
*/

DROP FUNCTION IF EXISTS clan_donate_gold(uuid, integer);

CREATE OR REPLACE FUNCTION clan_donate_gold(
  p_player_id uuid,
  p_amount integer
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id uuid;
  v_player_gold integer;
  v_player_name text;
BEGIN
  IF p_amount <= 0 THEN
    RETURN json_build_object('success', false, 'message', 'Invalid donation amount');
  END IF;

  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- FIX: Changed 'name' to 'username'
  SELECT gold, username INTO v_player_gold, v_player_name
  FROM players
  WHERE id = p_player_id;

  IF v_player_gold < p_amount THEN
    RETURN json_build_object('success', false, 'message', 'Insufficient gold');
  END IF;

  UPDATE players
  SET gold = gold - p_amount
  WHERE id = p_player_id;

  UPDATE clans
  SET gold = gold + p_amount
  WHERE id = v_clan_id;

  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'donation', format('%s donated %s gold to the clan treasury', 
    v_player_name, p_amount));

  RETURN json_build_object('success', true, 'message', 
    format('Donated %s gold to clan treasury', p_amount));
END;
$$;

GRANT EXECUTE ON FUNCTION clan_donate_gold(uuid, integer) TO authenticated;
