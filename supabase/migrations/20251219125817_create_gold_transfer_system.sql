/*
  # Create Gold Transfer System

  1. New Tables
    - `gold_transfers`
      - `id` (bigint, primary key, auto-increment)
      - `from_player_id` (uuid, references players.id)
      - `to_player_id` (uuid, references players.id)
      - `amount` (bigint, amount transferred before fee)
      - `fee` (bigint, transfer fee charged)
      - `net_amount` (bigint, amount received after fee)
      - `from_balance_after` (bigint, sender's balance after transfer)
      - `to_balance_after` (bigint, receiver's balance after transfer)
      - `created_at` (timestamptz, default now())

  2. Constants
    - Minimum transfer: 100 gold
    - Transfer fee: 10% of amount

  3. Security
    - Enable RLS on `gold_transfers` table
    - Players can view their own transfers (sent or received)
    - Admins can view all transfers

  4. RPC Functions
    - `action_transfer_gold(target_username, amount)` - Transfer gold to another player
*/

-- Create gold transfers table
CREATE TABLE IF NOT EXISTS gold_transfers (
  id bigint PRIMARY KEY GENERATED ALWAYS AS IDENTITY,
  from_player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  to_player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  amount bigint NOT NULL,
  fee bigint NOT NULL,
  net_amount bigint NOT NULL,
  from_balance_after bigint NOT NULL,
  to_balance_after bigint NOT NULL,
  created_at timestamptz DEFAULT now() NOT NULL
);

-- Create indexes for efficient queries
CREATE INDEX IF NOT EXISTS idx_gold_transfers_from_player ON gold_transfers(from_player_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_gold_transfers_to_player ON gold_transfers(to_player_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_gold_transfers_created_at ON gold_transfers(created_at DESC);

-- Enable RLS
ALTER TABLE gold_transfers ENABLE ROW LEVEL SECURITY;

-- Players can view their own transfers
CREATE POLICY "Players can view own transfers"
  ON gold_transfers FOR SELECT
  TO authenticated
  USING (
    from_player_id = auth.uid()
    OR to_player_id = auth.uid()
  );

-- Admins can view all transfers
CREATE POLICY "Admins can view all transfers"
  ON gold_transfers FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE id = auth.uid()
      AND is_admin = true
    )
  );

-- Create the transfer gold function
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
  INSERT INTO action_logs (player_id, action_type, details)
  VALUES (
    v_player_id,
    'GOLD_TRANSFER',
    jsonb_build_object(
      'target_username', target_username,
      'amount', amount,
      'fee', v_fee,
      'net_amount', v_net_amount,
      'balance_after', v_current_gold
    )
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
