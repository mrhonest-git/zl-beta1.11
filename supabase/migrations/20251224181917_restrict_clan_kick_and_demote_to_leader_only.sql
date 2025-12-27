/*
  # Restrict Clan Kick and Demote to Leader Only

  1. Changes
    - Update `clan_kick_member` to only allow Leaders (not Officers)
    - Ensure `clan_demote_member` remains Leader-only (already correct)

  2. Security
    - Only clan leaders should have the authority to kick or demote members
    - Officers can no longer kick members
*/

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

  -- Check permission - ONLY LEADER can kick
  IF v_kicker_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can kick members');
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

  -- Cannot kick yourself
  IF v_target_player_id = p_player_id THEN
    RETURN json_build_object('success', false, 'message', 'You cannot kick yourself');
  END IF;

  -- Remove from clan
  DELETE FROM clan_members WHERE player_id = v_target_player_id;

  -- Log kick
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'kick', format('%s was kicked from the clan', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s has been kicked from the clan', p_target_player_name));
END;
$$;