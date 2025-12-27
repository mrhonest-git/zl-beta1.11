/*
  # Update All Admin Functions to Use Friendly Player ID

  1. Changes
    - Update all admin moderation functions to accept friendly player_id (text) instead of UUID
    - Functions will look up the actual UUID from the player_id column
    - Maintains backward compatibility and security checks
    - Affected functions:
      * admin_mute_user_dms
      * admin_mute_user_chat
      * admin_unmute_user_dms
      * admin_unmute_user_chat
      * admin_remove_from_clan
      * admin_adjust_resources
      * admin_set_health
*/

-- Mute user from DMs
CREATE OR REPLACE FUNCTION admin_mute_user_dms(
  target_user_id text,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Update target user
  UPDATE players
  SET is_muted = true
  WHERE id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'MUTE_DMS',
    reason,
    json_build_object('target_username', v_target_username, 'target_player_id', target_user_id)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User muted from DMs'
  );
END;
$$;

-- Mute user from clan chat
CREATE OR REPLACE FUNCTION admin_mute_user_chat(
  target_user_id text,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Update target user
  UPDATE players
  SET chat_muted = true
  WHERE id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'MUTE_CHAT',
    reason,
    json_build_object('target_username', v_target_username, 'target_player_id', target_user_id)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User muted from clan chat'
  );
END;
$$;

-- Unmute user from DMs
CREATE OR REPLACE FUNCTION admin_unmute_user_dms(
  target_user_id text,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Update target user
  UPDATE players
  SET is_muted = false
  WHERE id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'UNMUTE_DMS',
    reason,
    json_build_object('target_username', v_target_username, 'target_player_id', target_user_id)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User unmuted from DMs'
  );
END;
$$;

-- Unmute user from clan chat
CREATE OR REPLACE FUNCTION admin_unmute_user_chat(
  target_user_id text,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Update target user
  UPDATE players
  SET chat_muted = false
  WHERE id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'UNMUTE_CHAT',
    reason,
    json_build_object('target_username', v_target_username, 'target_player_id', target_user_id)
  );

  RETURN json_build_object(
    'success', true,
    'message', 'User unmuted from clan chat'
  );
END;
$$;

-- Force remove user from clan
CREATE OR REPLACE FUNCTION admin_remove_from_clan(
  target_user_id text,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
  v_clan_name text;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Get clan name before removal
  SELECT c.name INTO v_clan_name
  FROM clans c
  INNER JOIN clan_members cm ON c.id = cm.clan_id
  WHERE cm.player_id = v_target_id;

  -- Remove from clan
  DELETE FROM clan_members
  WHERE player_id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'REMOVE_FROM_CLAN',
    reason,
    json_build_object(
      'target_username', v_target_username,
      'target_player_id', target_user_id,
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
  target_user_id text,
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
  v_target_id uuid;
  v_target_username text;
  v_changes jsonb := '{}';
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username INTO v_target_id, v_target_username
  FROM players
  WHERE player_id = target_user_id;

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
  WHERE id = v_target_id;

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
    v_target_id,
    'ADJUST_RESOURCES',
    reason,
    jsonb_build_object(
      'target_username', v_target_username,
      'target_player_id', target_user_id,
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
  target_user_id text,
  new_health int,
  reason text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_admin_id uuid;
  v_target_id uuid;
  v_target_username text;
  v_old_health int;
  v_max_health int;
BEGIN
  v_admin_id := auth.uid();
  
  -- Check if caller is admin
  IF NOT is_user_admin() THEN
    RETURN json_build_object('success', false, 'error', 'Unauthorized: Admin access required');
  END IF;

  -- Look up the actual UUID from the friendly player_id
  SELECT id, username, health, max_health 
  INTO v_target_id, v_target_username, v_old_health, v_max_health
  FROM players
  WHERE player_id = target_user_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'User not found');
  END IF;

  -- Clamp health between 0 and max_health
  new_health := GREATEST(0, LEAST(new_health, v_max_health));

  -- Update health
  UPDATE players
  SET health = new_health
  WHERE id = v_target_id;

  -- Log the action
  INSERT INTO admin_logs (admin_id, target_user_id, action_type, reason, details)
  VALUES (
    v_admin_id,
    v_target_id,
    'SET_HEALTH',
    reason,
    json_build_object(
      'target_username', v_target_username,
      'target_player_id', target_user_id,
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