/*
  # Fix Clan Promote/Demote Function Parameter Names

  1. Changes
    - Drop and recreate `clan_promote_member` with `p_player_id` instead of `p_leader_id`
    - Drop and recreate `clan_demote_member` with `p_player_id` instead of `p_leader_id`

  2. Details
    - All other clan RPC functions use `p_player_id` as the first parameter
    - This ensures consistency across all clan functions
    - Frontend calls use `p_player_id` in the callClanRPC helper
*/

-- Drop old functions
DROP FUNCTION IF EXISTS clan_promote_member(uuid, text);
DROP FUNCTION IF EXISTS clan_demote_member(uuid, text);

-- Recreate clan_promote_member with correct parameter name
CREATE OR REPLACE FUNCTION clan_promote_member(
  p_player_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get leader's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can promote members');
  END IF;

  -- Find target player
  SELECT p.id, cm.role INTO v_target_player_id, v_target_role
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.username) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  IF v_target_role != 'Member' THEN
    RETURN json_build_object('success', false, 'message', 'Player is not a member');
  END IF;

  -- Promote
  UPDATE clan_members
  SET role = 'Officer'
  WHERE player_id = v_target_player_id;

  -- Log promotion
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'promotion', format('%s was promoted to Officer', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s promoted to Officer', p_target_player_name));
END;
$$;

-- Recreate clan_demote_member with correct parameter name
CREATE OR REPLACE FUNCTION clan_demote_member(
  p_player_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get leader's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can demote officers');
  END IF;

  -- Find target player
  SELECT p.id, cm.role INTO v_target_player_id, v_target_role
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.username) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  IF v_target_role != 'Officer' THEN
    RETURN json_build_object('success', false, 'message', 'Player is not an officer');
  END IF;

  -- Demote
  UPDATE clan_members
  SET role = 'Member'
  WHERE player_id = v_target_player_id;

  -- Log demotion
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'demotion', format('%s was demoted to Member', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s demoted to Member', p_target_player_name));
END;
$$;