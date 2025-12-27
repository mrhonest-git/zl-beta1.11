/*
  # Fix Clan Rally Function Column Name

  ## Summary
  Fixes the `clan_rally` function to use the correct column name `username` instead of `name` which doesn't exist in the players table.

  ## Changes
    1. Updated `clan_rally` function to select `username` instead of `name` from players table
    2. No other changes to function logic

  ## Notes
    - This fixes the error: "column 'name' does not exist"
    - Function behavior remains identical, just uses correct column name
*/

CREATE OR REPLACE FUNCTION clan_rally(p_player_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_last_rally timestamptz;
  v_member_count integer;
  v_player_name text;
BEGIN
  -- Get clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can rally the clan');
  END IF;

  -- Check cooldown
  SELECT last_rally_at INTO v_last_rally
  FROM clans
  WHERE id = v_clan_id;

  IF v_last_rally IS NOT NULL AND v_last_rally + interval '24 hours' > now() THEN
    RETURN json_build_object('success', false, 'message', 
      format('Rally can be used again in %s', 
        to_char((v_last_rally + interval '24 hours') - now(), 'HH24:MI:SS')));
  END IF;

  -- Get player username (fixed: was 'name', should be 'username')
  SELECT username INTO v_player_name FROM players WHERE id = p_player_id;

  -- Grant +6 turns to all clan members (respecting cap)
  UPDATE players p
  SET turns = LEAST(
    turns + 6,
    CASE 
      WHEN p.faction = 'Hermes' THEN 90
      ELSE 80
    END
  )
  FROM clan_members cm
  WHERE cm.player_id = p.id
    AND cm.clan_id = v_clan_id;

  -- Get affected member count
  GET DIAGNOSTICS v_member_count = ROW_COUNT;

  -- Update last rally time
  UPDATE clans
  SET last_rally_at = now()
  WHERE id = v_clan_id;

  -- Log rally
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'rally', 
    format('%s rallied the clan! All members gain +6 turns', v_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('Rally successful! %s clan members gained +6 turns', v_member_count));
END;
$$;
