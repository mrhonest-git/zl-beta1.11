/*
  # Fix Clan RPC Function Signatures

  1. Changes
    - Drop and recreate clan_invite_player to use p_player_id instead of p_inviter_id
    - Drop and recreate clan_kick_member to use p_player_id instead of p_kicker_id
    - This matches how the functions are called from the frontend via callClanRPC

  2. Notes
    - callClanRPC automatically adds p_player_id parameter
    - No functionality changes, just parameter name alignment
*/

-- Drop old function
DROP FUNCTION IF EXISTS clan_invite_player(uuid, text);

-- Recreate with correct signature
CREATE OR REPLACE FUNCTION clan_invite_player(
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
  v_inviter_role text;
  v_target_player_id uuid;
  v_target_clan_id uuid;
  v_member_count integer;
  v_can_rejoin_at timestamptz;
BEGIN
  -- Get inviter's clan and role
  SELECT clan_id, role INTO v_clan_id, v_inviter_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_inviter_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can invite members');
  END IF;

  -- Find target player
  SELECT id INTO v_target_player_id
  FROM players
  WHERE LOWER(username) = LOWER(p_target_player_name);

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found');
  END IF;

  -- Check if target is already in a clan
  SELECT clan_id, can_rejoin_at INTO v_target_clan_id, v_can_rejoin_at
  FROM clan_members
  WHERE player_id = v_target_player_id;

  IF FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player is already in a clan');
  END IF;

  -- Check cooldown
  IF v_can_rejoin_at IS NOT NULL AND v_can_rejoin_at > now() THEN
    RETURN json_build_object('success', false, 'message', 
      format('Player cannot join a clan for %s more', 
        to_char(v_can_rejoin_at - now(), 'HH24:MI:SS')));
  END IF;

  -- Check clan member cap
  SELECT member_count INTO v_member_count
  FROM clans
  WHERE id = v_clan_id;

  IF v_member_count >= 20 THEN
    RETURN json_build_object('success', false, 'message', 'Clan is full (20/20 members)');
  END IF;

  -- Create invite (or update if exists)
  INSERT INTO clan_invites (clan_id, player_id, invited_by)
  VALUES (v_clan_id, v_target_player_id, p_player_id)
  ON CONFLICT (clan_id, player_id) DO UPDATE
  SET invited_by = p_player_id, created_at = now();

  RETURN json_build_object('success', true, 'message', 
    format('Invitation sent to %s', p_target_player_name));
END;
$$;

-- Drop old kick function
DROP FUNCTION IF EXISTS clan_kick_member(uuid, text);

-- Recreate with correct signature
CREATE OR REPLACE FUNCTION clan_kick_member(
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
  v_kicker_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get kicker's clan and role
  SELECT clan_id, role INTO v_clan_id, v_kicker_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_kicker_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can kick members');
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

  -- Cannot kick leader
  IF v_target_role = 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Cannot kick the clan leader');
  END IF;

  -- Officers can only kick members, not other officers
  IF v_kicker_role = 'Officer' AND v_target_role = 'Officer' THEN
    RETURN json_build_object('success', false, 'message', 'Officers cannot kick other officers');
  END IF;

  -- Remove from clan
  DELETE FROM clan_members WHERE player_id = v_target_player_id;

  -- Set cooldown
  INSERT INTO clan_members (player_id, clan_id, can_rejoin_at)
  VALUES (v_target_player_id, NULL, now() + interval '24 hours')
  ON CONFLICT (player_id) DO UPDATE
  SET can_rejoin_at = now() + interval '24 hours';

  -- Update member count
  UPDATE clans
  SET member_count = member_count - 1
  WHERE id = v_clan_id;

  -- Log kick
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'kick', format('%s was kicked from the clan', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s has been kicked from the clan', p_target_player_name));
END;
$$;
