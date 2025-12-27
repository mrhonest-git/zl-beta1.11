/*
  # Fix Gold Transfer Action Log Insert

  1. Changes
    - Update action_transfer_gold function to use correct action_logs columns
    - Replace "details" column with proper "result_text" and "rewards" columns
    - Ensure proper logging format consistent with other actions

  2. Notes
    - The action_logs table uses result_text, rewards, and cost columns
    - Not a "details" column as was incorrectly used
*/

CREATE OR REPLACE FUNCTION action_transfer_gold(
  target_username text,
  amount bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_target_id uuid;
  v_current_gold bigint;
  v_target_gold bigint;
  v_fee bigint;
  v_net_amount bigint;
  v_player_username text;
  v_target_player_id text;
  v_transfer_id bigint;
BEGIN
  -- Get player info
  v_player_id := auth.uid();
  
  SELECT gold, username, player_id INTO v_current_gold, v_player_username, v_target_player_id
  FROM players
  WHERE id = v_player_id;

  IF v_player_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Player not found');
  END IF;

  -- Validate minimum transfer amount
  IF amount < 100 THEN
    RETURN jsonb_build_object('success', false, 'message', 'Minimum transfer amount is 100 gold');
  END IF;

  -- Get target player
  SELECT id, gold INTO v_target_id, v_target_gold
  FROM players
  WHERE username = target_username;

  IF v_target_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Target player not found');
  END IF;

  -- Prevent self-transfer
  IF v_player_id = v_target_id THEN
    RETURN jsonb_build_object('success', false, 'message', 'Cannot transfer gold to yourself');
  END IF;

  -- Calculate fee (10%)
  v_fee := GREATEST(amount / 10, 10);
  v_net_amount := amount - v_fee;

  -- Check if player has enough gold (amount + fee is taken from sender)
  IF v_current_gold < amount THEN
    RETURN jsonb_build_object('success', false, 'message', 'Insufficient gold');
  END IF;

  -- Perform the transfer
  UPDATE players
  SET gold = gold - amount
  WHERE id = v_player_id;

  UPDATE players
  SET gold = gold + v_net_amount
  WHERE id = v_target_id;

  -- Get updated balances
  v_current_gold := v_current_gold - amount;
  v_target_gold := v_target_gold + v_net_amount;

  -- Log the transfer
  INSERT INTO gold_transfers (
    from_player_id,
    to_player_id,
    amount,
    fee,
    net_amount,
    from_balance_after,
    to_balance_after
  ) VALUES (
    v_player_id,
    v_target_id,
    amount,
    v_fee,
    v_net_amount,
    v_current_gold,
    v_target_gold
  ) RETURNING id INTO v_transfer_id;

  -- Log the action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    v_player_id,
    'GOLD_TRANSFER',
    format('Transferred %s gold to %s (fee: %s, they received: %s)', amount, target_username, v_fee, v_net_amount),
    jsonb_build_object(
      'target_username', target_username,
      'net_amount', v_net_amount
    ),
    jsonb_build_object(
      'gold', amount,
      'fee', v_fee
    ),
    true
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', format('Transferred %s gold to %s (fee: %s, they received: %s)', amount, target_username, v_fee, v_net_amount),
    'gold', v_current_gold,
    'amount', amount,
    'fee', v_fee,
    'net_amount', v_net_amount,
    'target_username', target_username
  );
END;
$$;
