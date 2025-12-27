/*
  # Create Rules RPC Functions

  1. Functions
    - `get_game_rules()` - Get current rules and player acceptance status
    - `accept_game_rules(p_player_id)` - Accept current version of rules
    - `update_game_rules(p_admin_id, p_new_content)` - Admin updates rules
*/

-- Get game rules and check if player has accepted current version
CREATE OR REPLACE FUNCTION get_game_rules()
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_rules record;
  v_has_accepted boolean;
  v_result json;
BEGIN
  -- Get the current rules (should only be one row)
  SELECT * INTO v_rules
  FROM game_rules
  ORDER BY updated_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Rules not found'
    );
  END IF;

  -- Check if current player has accepted the current version
  SELECT EXISTS (
    SELECT 1
    FROM player_rules_acceptance
    WHERE player_id = auth.uid()
    AND rules_version_at_acceptance >= v_rules.updated_at
  ) INTO v_has_accepted;

  -- Build result
  v_result := json_build_object(
    'success', true,
    'content', v_rules.content,
    'updated_at', v_rules.updated_at,
    'has_accepted', COALESCE(v_has_accepted, false)
  );

  RETURN v_result;
END;
$$;

-- Accept current version of game rules
CREATE OR REPLACE FUNCTION accept_game_rules(
  p_player_id uuid
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_rules_version timestamptz;
BEGIN
  -- Verify caller is the player
  IF auth.uid() != p_player_id THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Unauthorized'
    );
  END IF;

  -- Get current rules version
  SELECT updated_at INTO v_rules_version
  FROM game_rules
  ORDER BY updated_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Rules not found'
    );
  END IF;

  -- Insert or update acceptance
  INSERT INTO player_rules_acceptance (
    player_id,
    accepted_at,
    rules_version_at_acceptance
  )
  VALUES (
    p_player_id,
    now(),
    v_rules_version
  )
  ON CONFLICT (player_id)
  DO UPDATE SET
    accepted_at = now(),
    rules_version_at_acceptance = v_rules_version;

  RETURN json_build_object(
    'success', true,
    'message', 'Rules accepted'
  );
END;
$$;

-- Admin function to update game rules
CREATE OR REPLACE FUNCTION update_game_rules(
  p_admin_id uuid,
  p_new_content text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_is_admin boolean;
  v_rules_id uuid;
BEGIN
  -- Verify caller is admin
  SELECT is_admin INTO v_is_admin
  FROM players
  WHERE id = p_admin_id;

  IF NOT COALESCE(v_is_admin, false) THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Admin access required'
    );
  END IF;

  -- Verify caller matches auth
  IF auth.uid() != p_admin_id THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Unauthorized'
    );
  END IF;

  -- Get the rules ID (should only be one row)
  SELECT id INTO v_rules_id
  FROM game_rules
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Rules not found'
    );
  END IF;

  -- Update the rules
  UPDATE game_rules
  SET
    content = p_new_content,
    updated_at = now(),
    updated_by = p_admin_id
  WHERE id = v_rules_id;

  RETURN json_build_object(
    'success', true,
    'message', 'Rules updated successfully'
  );
END;
$$;