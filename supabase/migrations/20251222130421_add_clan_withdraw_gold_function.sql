/*
  # Add Clan Gold Withdrawal Function

  1. New Function
    - `clan_withdraw_gold` - Allows Officers and Leaders to withdraw gold from clan treasury

  2. Rules
    - Only Officers and Leaders can withdraw gold
    - Cannot withdraw more than available in treasury
    - Withdrawal is logged in clan logs

  3. Security
    - Function checks role permissions
    - Validates gold availability
    - All operations are atomic
*/

-- Add clan withdrawal function
CREATE OR REPLACE FUNCTION clan_withdraw_gold(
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
  v_role text;
  v_clan_gold integer;
  v_player_name text;
BEGIN
  -- Check amount
  IF p_amount <= 0 THEN
    RETURN json_build_object('success', false, 'message', 'Invalid withdrawal amount');
  END IF;

  -- Get player's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission (only Officers and Leaders can withdraw)
  IF v_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can withdraw gold from the clan treasury');
  END IF;

  -- Check clan gold
  SELECT gold INTO v_clan_gold
  FROM clans
  WHERE id = v_clan_id;

  IF v_clan_gold < p_amount THEN
    RETURN json_build_object('success', false, 'message',
      format('Insufficient clan gold. Treasury has %s gold', v_clan_gold));
  END IF;

  -- Get player name for logging
  SELECT name INTO v_player_name
  FROM players
  WHERE id = p_player_id;

  -- Transfer gold from clan to player
  UPDATE clans
  SET gold = gold - p_amount
  WHERE id = v_clan_id;

  UPDATE players
  SET gold = gold + p_amount
  WHERE id = p_player_id;

  -- Log withdrawal
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'withdrawal',
    format('%s withdrew %s gold from the clan treasury', v_player_name, p_amount));

  RETURN json_build_object('success', true, 'message',
    format('Withdrew %s gold from clan treasury', p_amount));
END;
$$;