/*
  # Create Admin RPC Functions

  1. Admin Validation
    - Helper function to check if user is admin

  2. Admin Moderation Functions
    - `admin_mute_user_dms(target_user_id, reason)` - Mute user from DMs
    - `admin_mute_user_chat(target_user_id, reason)` - Mute user from clan chat
    - `admin_unmute_user_dms(target_user_id, reason)` - Unmute user from DMs
    - `admin_unmute_user_chat(target_user_id, reason)` - Unmute user from chat
    - `admin_remove_from_clan(target_user_id, reason)` - Force remove from clan
    - `admin_adjust_resources(target_user_id, gold, food, wood, stone, reason)` - Adjust resources
    - `admin_set_health(target_user_id, new_health, reason)` - Set health (incapacitate/revive)
    - `admin_get_dm_reports(limit)` - Get DM reports with context
    - `admin_get_logs(limit)` - Get admin action logs

  3. Security
    - All functions check if caller is admin
    - All actions are logged to admin_logs
    - Functions return error if not admin
*/

-- Helper function to check if user is admin
CREATE OR REPLACE FUNCTION is_user_admin()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM players
    WHERE id = auth.uid()
    AND is_admin = true
  );
END;
$$;

-- Mute user from DMs
CREATE OR REPLACE FUNCTION admin_mute_user_dms(
  target_user_id uuid,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Update target user
  UPDATE players
  SET is_muted = true
  WHERE id = target_user_id
  RETURNING username INTO v_target_username;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'MUTE_DMS',
    reason,
    json_build_object('target_username', v_target_username)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User muted from DMs'
  );
END;
$$;

-- Mute user from clan chat
CREATE OR REPLACE FUNCTION admin_mute_user_chat(
  target_user_id uuid,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Update target user
  UPDATE players
  SET chat_muted = true
  WHERE id = target_user_id
  RETURNING username INTO v_target_username;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'MUTE_CHAT',
    reason,
    json_build_object('target_username', v_target_username)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User muted from clan chat'
  );
END;
$$;

-- Unmute user from DMs
CREATE OR REPLACE FUNCTION admin_unmute_user_dms(
  target_user_id uuid,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Update target user
  UPDATE players
  SET is_muted = false
  WHERE id = target_user_id
  RETURNING username INTO v_target_username;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'UNMUTE_DMS',
    reason,
    json_build_object('target_username', v_target_username)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User unmuted from DMs'
  );
END;
$$;

-- Unmute user from clan chat
CREATE OR REPLACE FUNCTION admin_unmute_user_chat(
  target_user_id uuid,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Update target user
  UPDATE players
  SET chat_muted = false
  WHERE id = target_user_id
  RETURNING username INTO v_target_username;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'UNMUTE_CHAT',
    reason,
    json_build_object('target_username', v_target_username)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User unmuted from clan chat'
  );
END;
$$;

-- Force remove user from clan
CREATE OR REPLACE FUNCTION admin_remove_from_clan(
  target_user_id uuid,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
  v_clan_name text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Get target user info
  SELECT username INTO v_target_username
  FROM players
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Get clan name before removal
  SELECT c.name INTO v_clan_name
  FROM clans c
  INNER JOIN clan_members cm ON c.id = cm.clan_id
  WHERE cm.player_id = target_user_id;

  -- Remove from clan
  DELETE FROM clan_members
  WHERE player_id = target_user_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'REMOVE_FROM_CLAN',
    reason,
    json_build_object(
      'target_username', v_target_username,
      'clan_name', COALESCE(v_clan_name, 'None')
    )
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User removed from clan'
  );
END;
$$;

-- Adjust user resources
CREATE OR REPLACE FUNCTION admin_adjust_resources(
  target_user_id uuid,
  gold_amount int DEFAULT NULL,
  food_amount int DEFAULT NULL,
  wood_amount int DEFAULT NULL,
  stone_amount int DEFAULT NULL,
  reason text DEFAULT 'Admin adjustment'
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
  v_changes jsonb := '{}';
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Get target username
  SELECT username INTO v_target_username
  FROM players
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Update resources
  UPDATE players
  SET 
    gold = CASE WHEN gold_amount IS NOT NULL THEN GREATEST(0, gold_amount) ELSE gold END,
    food = CASE WHEN food_amount IS NOT NULL THEN GREATEST(0, food_amount) ELSE food END,
    wood = CASE WHEN wood_amount IS NOT NULL THEN GREATEST(0, wood_amount) ELSE wood END,
    stone = CASE WHEN stone_amount IS NOT NULL THEN GREATEST(0, stone_amount) ELSE stone END
  WHERE id = target_user_id;

  -- Build changes object
  IF gold_amount IS NOT NULL THEN
    v_changes := jsonb_set(v_changes, '{gold}', to_jsonb(gold_amount));
  END IF;
  IF food_amount IS NOT NULL THEN
    v_changes := jsonb_set(v_changes, '{food}', to_jsonb(food_amount));
  END IF;
  IF wood_amount IS NOT NULL THEN
    v_changes := jsonb_set(v_changes, '{wood}', to_jsonb(wood_amount));
  END IF;
  IF stone_amount IS NOT NULL THEN
    v_changes := jsonb_set(v_changes, '{stone}', to_jsonb(stone_amount));
  END IF;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'ADJUST_RESOURCES',
    reason,
    jsonb_build_object(
      'target_username', v_target_username,
      'changes', v_changes
    )
  );

  RETURN json_build_object(
    'success', true,
    'message', 'Resources adjusted'
  );
END;
$$;

-- Set player health (incapacitate or revive)
CREATE OR REPLACE FUNCTION admin_set_health(
  target_user_id uuid,
  new_health int,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_username text;
  v_old_health int;
  v_max_health int;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Get target user info
  SELECT username, health, max_health INTO v_target_username, v_old_health, v_max_health
  FROM players
  WHERE id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Clamp health between 0 and max_health
  new_health := GREATEST(0, LEAST(new_health, v_max_health));

  -- Update health
  UPDATE players
  SET health = new_health
  WHERE id = target_user_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    target_user_id,
    'SET_HEALTH',
    reason,
    json_build_object(
      'target_username', v_target_username,
      'old_health', v_old_health,
      'new_health', new_health
    )
  );

  RETURN json_build_object(
    'success', true,
    'message', 'Health updated',
    'new_health', new_health
  );
END;
$$;

-- Get DM reports for admin review
CREATE OR REPLACE FUNCTION admin_get_dm_reports(
  report_limit int DEFAULT 50
)
RETURNS TABLE (
  id uuid,
  reporter_id uuid,
  reporter_username text,
  reported_user_id uuid,
  reported_username text,
  message_snapshot jsonb,
  context_snapshot jsonb,
  reason text,
  status text,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RAISE EXCEPTION 'Unauthorized: Admin access required';
  END IF;

  RETURN QUERY
  SELECT 
    r.id,
    r.reporter_id,
    p1.username as reporter_username,
    r.reported_user_id,
    p2.username as reported_username,
    r.message_snapshot,
    r.context_snapshot,
    r.reason,
    r.status,
    r.created_at
  FROM dm_reports r
  LEFT JOIN players p1 ON r.reporter_id = p1.id
  LEFT JOIN players p2 ON r.reported_user_id = p2.id
  ORDER BY r.created_at DESC
  LIMIT report_limit;
END;
$$;

-- Get admin action logs
CREATE OR REPLACE FUNCTION admin_get_logs(
  log_limit int DEFAULT 100
)
RETURNS TABLE (
  id uuid,
  admin_id uuid,
  admin_username text,
  target_user_id uuid,
  target_username text,
  action_type text,
  reason text,
  details jsonb,
  created_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RAISE EXCEPTION 'Unauthorized: Admin access required';
  END IF;

  RETURN QUERY
  SELECT 
    l.id,
    l.admin_id,
    p1.username as admin_username,
    l.target_user_id,
    p2.username as target_username,
    l.action_type,
    l.reason,
    l.details,
    l.created_at
  FROM admin_logs l
  LEFT JOIN players p1 ON l.admin_id = p1.id
  LEFT JOIN players p2 ON l.target_user_id = p2.id
  ORDER BY l.created_at DESC
  LIMIT log_limit;
END;
$$;