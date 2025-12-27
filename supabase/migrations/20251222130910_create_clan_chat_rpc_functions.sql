/*
  # Create Clan Chat RPC Functions

  1. Functions
    - `send_clan_message(p_message text)` - Send a message to your clan's chat
    - `fetch_clan_messages(p_limit integer)` - Fetch recent clan messages with player info
*/

-- Function: Send a clan chat message
CREATE OR REPLACE FUNCTION send_clan_message(p_message text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_result json;
BEGIN
  -- Get the player's ID
  SELECT id INTO v_player_id
  FROM players
  WHERE id = auth.uid();

  IF v_player_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Player not found');
  END IF;

  -- Get the player's clan
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = v_player_id;

  IF v_clan_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'You are not in a clan');
  END IF;

  -- Validate message
  IF p_message IS NULL OR trim(p_message) = '' THEN
    RETURN json_build_object('success', false, 'error', 'Message cannot be empty');
  END IF;

  IF length(p_message) > 500 THEN
    RETURN json_build_object('success', false, 'error', 'Message too long (max 500 characters)');
  END IF;

  -- Insert the message
  INSERT INTO clan_chat (clan_id, player_id, message)
  VALUES (v_clan_id, v_player_id, trim(p_message));

  RETURN json_build_object('success', true);
END;
$$;

-- Function: Fetch recent clan messages
CREATE OR REPLACE FUNCTION fetch_clan_messages(p_limit integer DEFAULT 50)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player_id uuid;
  v_clan_id uuid;
  v_messages json;
BEGIN
  -- Get the player's ID
  SELECT id INTO v_player_id
  FROM players
  WHERE id = auth.uid();

  IF v_player_id IS NULL THEN
    RETURN '[]'::json;
  END IF;

  -- Get the player's clan
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = v_player_id;

  IF v_clan_id IS NULL THEN
    RETURN '[]'::json;
  END IF;

  -- Fetch recent messages with player info
  SELECT json_agg(
    json_build_object(
      'id', cc.id,
      'message', cc.message,
      'created_at', cc.created_at,
      'player', json_build_object(
        'id', p.id,
        'player_id', p.player_id,
        'username', p.username,
        'level', p.level,
        'donor_tier', p.donor_tier
      )
    )
    ORDER BY cc.created_at DESC
  )
  INTO v_messages
  FROM (
    SELECT * FROM clan_chat
    WHERE clan_id = v_clan_id
    ORDER BY created_at DESC
    LIMIT p_limit
  ) cc
  JOIN players p ON p.id = cc.player_id;

  RETURN COALESCE(v_messages, '[]'::json);
END;
$$;
