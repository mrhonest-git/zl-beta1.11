/*
  # Admin RPC Functions for Donor and Admin Management

  1. New Functions
    - `admin_set_donor_tier(target_username, new_tier)` - Set player's donor tier
    - `admin_set_admin(target_username, new_admin_status)` - Set player's admin status
    - `admin_get_recent_actions(limit_count)` - Get recent admin actions
  
  2. Logging
    - All admin actions are logged to admin_logs table
    - Includes old/new values, target username, and admin who performed action
  
  3. Security
    - Functions only executable by users with is_admin = true
    - All changes are server-side and cannot be bypassed
    - RLS prevents direct table updates
*/

-- ============================================================================
-- ADMIN: Set Donor Tier
-- ============================================================================
CREATE OR REPLACE FUNCTION admin_set_donor_tier(
  p_target_username text,
  p_new_tier text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin record;
  v_target record;
  v_old_tier text;
  v_log_id bigint;
BEGIN
  -- Get admin user
  SELECT * INTO v_admin FROM players WHERE id = auth.uid();
  
  IF v_admin IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  
  -- Check admin status
  IF NOT v_admin.is_admin THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;
  
  -- Validate donor tier
  IF p_new_tier NOT IN ('NONE', 'GREEN', 'ORANGE', 'RED', 'PURPLE') THEN
    RAISE EXCEPTION 'Invalid donor tier. Must be one of: NONE, GREEN, ORANGE, RED, PURPLE';
  END IF;
  
  -- Find target player
  SELECT * INTO v_target FROM players WHERE LOWER(username) = LOWER(p_target_username);
  
  IF v_target IS NULL THEN
    RAISE EXCEPTION 'Player "%" not found', p_target_username;
  END IF;
  
  -- Store old tier
  v_old_tier := v_target.donor_tier;
  
  -- Update donor tier
  UPDATE players
  SET donor_tier = p_new_tier
  WHERE id = v_target.id;
  
  -- Log action
  INSERT INTO admin_logs (
    admin_id,
    action_type,
    target_player_id,
    details
  ) VALUES (
    v_admin.id,
    'SET_DONOR_TIER',
    v_target.id,
    jsonb_build_object(
      'target_username', v_target.username,
      'old_tier', v_old_tier,
      'new_tier', p_new_tier
    )
  ) RETURNING id INTO v_log_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'message', format('Donor tier for %s updated from %s to %s', v_target.username, v_old_tier, p_new_tier),
    'targetUsername', v_target.username,
    'oldTier', v_old_tier,
    'newTier', p_new_tier,
    'logId', v_log_id
  );
END;
$$;

-- ============================================================================
-- ADMIN: Set Admin Status
-- ============================================================================
CREATE OR REPLACE FUNCTION admin_set_admin(
  p_target_username text,
  p_new_admin_status boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin record;
  v_target record;
  v_old_status boolean;
  v_log_id bigint;
BEGIN
  -- Get admin user
  SELECT * INTO v_admin FROM players WHERE id = auth.uid();
  
  IF v_admin IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  
  -- Check admin status
  IF NOT v_admin.is_admin THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;
  
  -- Find target player
  SELECT * INTO v_target FROM players WHERE LOWER(username) = LOWER(p_target_username);
  
  IF v_target IS NULL THEN
    RAISE EXCEPTION 'Player "%" not found', p_target_username;
  END IF;
  
  -- Prevent removing own admin status
  IF v_target.id = v_admin.id AND NOT p_new_admin_status THEN
    RAISE EXCEPTION 'Cannot remove your own admin privileges';
  END IF;
  
  -- Store old status
  v_old_status := v_target.is_admin;
  
  -- Update admin status
  UPDATE players
  SET is_admin = p_new_admin_status
  WHERE id = v_target.id;
  
  -- Log action
  INSERT INTO admin_logs (
    admin_id,
    action_type,
    target_player_id,
    details
  ) VALUES (
    v_admin.id,
    'SET_ADMIN_STATUS',
    v_target.id,
    jsonb_build_object(
      'target_username', v_target.username,
      'old_status', v_old_status,
      'new_status', p_new_admin_status
    )
  ) RETURNING id INTO v_log_id;
  
  RETURN jsonb_build_object(
    'success', true,
    'message', format('Admin status for %s updated from %s to %s', v_target.username, v_old_status, p_new_admin_status),
    'targetUsername', v_target.username,
    'oldStatus', v_old_status,
    'newStatus', p_new_admin_status,
    'logId', v_log_id
  );
END;
$$;

-- ============================================================================
-- ADMIN: Get Recent Actions
-- ============================================================================
CREATE OR REPLACE FUNCTION admin_get_recent_actions(p_limit integer DEFAULT 20)
RETURNS TABLE (
  id bigint,
  created_at timestamptz,
  admin_username text,
  action_type text,
  target_username text,
  details jsonb
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin record;
BEGIN
  -- Get admin user
  SELECT * INTO v_admin FROM players WHERE id = auth.uid();
  
  IF v_admin IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  
  -- Check admin status
  IF NOT v_admin.is_admin THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;
  
  -- Return recent actions with usernames
  RETURN QUERY
  SELECT 
    al.id,
    al.created_at,
    ap.username as admin_username,
    al.action_type,
    tp.username as target_username,
    al.details
  FROM admin_logs al
  JOIN players ap ON al.admin_id = ap.id
  LEFT JOIN players tp ON al.target_player_id = tp.id
  ORDER BY al.created_at DESC
  LIMIT p_limit;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION admin_set_donor_tier(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION admin_set_admin(text, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION admin_get_recent_actions(integer) TO authenticated;
