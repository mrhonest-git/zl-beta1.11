/*
  # Simplify Admin Turn Adjustment

  1. Changes
    - Make reason parameter optional with default value
    - Simplifies the admin UI workflow
*/

-- Update admin_adjust_turns to have optional reason
CREATE OR REPLACE FUNCTION admin_adjust_turns(
  target_user_id uuid,
  turn_amount int,
  reason text DEFAULT 'Admin turn adjustment'
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
  v_old_turns int;
  v_turn_cap int;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Get target user info
  SELECT username, turns, turn_cap INTO v_target_username, v_old_turns, v_turn_cap
  FROM players
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Clamp turns between 0 and turn_cap
  turn_amount := GREATEST(0, LEAST(turn_amount, v_turn_cap));

  -- Update turns
  UPDATE players
  SET turns = turn_amount
  WHERE id = target_user_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'ADJUST_TURNS',
    reason,
    json_build_object(
      'target_username', v_target_username,
      'old_turns', v_old_turns,
      'new_turns', turn_amount
    )
  );

  RETURN json_build_object(
    'success', true,
    'message', 'Turns adjusted',
    'new_turns', turn_amount
  );
END;
$$;