/*
  # Create Global Chat RPC Functions

  1. Functions
    - `send_global_message(p_message text)` - Send a global chat message
    - `fetch_global_messages(p_limit integer)` - Fetch recent global messages with player info
*/

-- Function: Send a global chat message
CREATE OR REPLACE FUNCTION send_global_message(p_message text)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player_id uuid;
  v_result json;
BEGIN
  -- Get the player's ID
  SELECT id INTO v_player_id
  FROM players
  WHERE id = auth.uid();

  IF v_player_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Player not found');
  END IF;

  -- Validate message
  IF p_message IS NULL OR trim(p_message) = '' THEN
    RETURN json_build_object('success', false, 'error', 'Message cannot be empty');
  END IF;

  IF length(p_message) > 500 THEN
    RETURN json_build_object('success', false, 'error', 'Message too long (max 500 characters)');
  END IF;

  -- Insert the message
  INSERT INTO global_chat (player_id, message)
  VALUES (v_player_id, trim(p_message));

  RETURN json_build_object('success', true);
END;
$$;

-- Function: Fetch recent global messages
CREATE OR REPLACE FUNCTION fetch_global_messages(p_limit integer DEFAULT 50)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_messages json;
BEGIN
  -- Fetch recent messages with player info
  SELECT json_agg(
    json_build_object(
      'id', gc.id,
      'message', gc.message,
      'created_at', gc.created_at,
      'player', json_build_object(
        'id', p.id,
        'player_id', p.player_id,
        'username', p.username,
        'level', p.level,
        'is_donor', p.is_donor,
        'donor_emblem', p.donor_emblem
      )
    )
    ORDER BY gc.created_at DESC
  )
  INTO v_messages
  FROM (
    SELECT * FROM global_chat
    ORDER BY created_at DESC
    LIMIT p_limit
  ) gc
  JOIN players p ON p.id = gc.player_id;

  RETURN COALESCE(v_messages, '[]'::json);
END;
$$;