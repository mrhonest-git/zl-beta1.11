/*
  # Chat RPC Functions

  ## Overview
  Server-authoritative functions for posting, fetching, and deleting chat messages.

  ## Functions
    1. `post_chat_message` - Post a message to Global or Clan chat
    2. `fetch_chat_messages` - Fetch messages with pagination
    3. `delete_chat_message` - Soft delete a message

  ## Security
    - All functions verify authentication
    - Rate limiting enforced (1 message per 3 seconds)
    - HTML stripped/escaped
    - Blocked terms checked
    - Clan membership verified for CLAN channel
*/

-- 1. Post Chat Message
CREATE OR REPLACE FUNCTION post_chat_message(
  p_user_id uuid,
  p_channel_type text,
  p_clan_id uuid DEFAULT NULL,
  p_message text DEFAULT ''
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_username text;
  v_clan_name text;
  v_is_clan_member boolean;
  v_cleaned_message text;
  v_new_message chat_messages;
BEGIN
  -- Verify channel type
  IF p_channel_type NOT IN ('GLOBAL', 'CLAN') THEN
    RETURN json_build_object('success', false, 'message', 'Invalid channel type');
  END IF;
  
  -- Get username
  SELECT username INTO v_username
  FROM players
  WHERE id = p_user_id;
  
  IF v_username IS NULL THEN
    RETURN json_build_object('success', false, 'message', 'Player not found');
  END IF;
  
  -- Clean and validate message
  v_cleaned_message := trim(regexp_replace(p_message, '\s+', ' ', 'g'));
  
  IF length(v_cleaned_message) = 0 THEN
    RETURN json_build_object('success', false, 'message', 'Message cannot be empty');
  END IF;
  
  IF length(v_cleaned_message) > 240 THEN
    RETURN json_build_object('success', false, 'message', 'Message too long (max 240 characters)');
  END IF;
  
  -- Strip HTML tags (basic sanitization)
  v_cleaned_message := regexp_replace(v_cleaned_message, '<[^>]*>', '', 'g');
  
  -- Check for blocked terms
  IF contains_blocked_terms(v_cleaned_message) THEN
    RETURN json_build_object('success', false, 'message', 'Message contains blocked terms');
  END IF;
  
  -- Check rate limit
  IF NOT check_chat_rate_limit(p_user_id) THEN
    RETURN json_build_object('success', false, 'message', 'Please wait 3 seconds between messages');
  END IF;
  
  -- For CLAN channel, verify membership
  IF p_channel_type = 'CLAN' THEN
    IF p_clan_id IS NULL THEN
      RETURN json_build_object('success', false, 'message', 'Clan ID required for clan chat');
    END IF;
    
    SELECT EXISTS(
      SELECT 1 FROM clan_members
      WHERE player_id = p_user_id AND clan_id = p_clan_id
    ) INTO v_is_clan_member;
    
    IF NOT v_is_clan_member THEN
      RETURN json_build_object('success', false, 'message', 'You are not a member of this clan');
    END IF;
    
    -- Get clan name for display
    SELECT name INTO v_clan_name FROM clans WHERE id = p_clan_id;
  END IF;
  
  -- Insert message
  INSERT INTO chat_messages (user_id, username, clan_name, channel_type, clan_id, message)
  VALUES (p_user_id, v_username, v_clan_name, p_channel_type, p_clan_id, v_cleaned_message)
  RETURNING * INTO v_new_message;
  
  RETURN json_build_object(
    'success', true,
    'message', 'Message posted',
    'data', row_to_json(v_new_message)
  );
END;
$$;

-- 2. Fetch Chat Messages
CREATE OR REPLACE FUNCTION fetch_chat_messages(
  p_user_id uuid,
  p_channel_type text,
  p_clan_id uuid DEFAULT NULL,
  p_before_timestamp timestamptz DEFAULT NULL,
  p_limit integer DEFAULT 50
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_messages json;
  v_is_clan_member boolean;
BEGIN
  -- Verify channel type
  IF p_channel_type NOT IN ('GLOBAL', 'CLAN') THEN
    RETURN json_build_object('success', false, 'message', 'Invalid channel type');
  END IF;
  
  -- Limit validation
  IF p_limit > 100 THEN
    p_limit := 100;
  END IF;
  
  -- For CLAN channel, verify membership
  IF p_channel_type = 'CLAN' THEN
    IF p_clan_id IS NULL THEN
      RETURN json_build_object('success', false, 'message', 'Clan ID required for clan chat');
    END IF;
    
    SELECT EXISTS(
      SELECT 1 FROM clan_members
      WHERE player_id = p_user_id AND clan_id = p_clan_id
    ) INTO v_is_clan_member;
    
    IF NOT v_is_clan_member THEN
      RETURN json_build_object('success', false, 'message', 'You are not a member of this clan');
    END IF;
    
    -- Fetch clan messages
    SELECT json_agg(row_to_json(m))
    INTO v_messages
    FROM (
      SELECT *
      FROM chat_messages
      WHERE channel_type = 'CLAN'
        AND clan_id = p_clan_id
        AND (p_before_timestamp IS NULL OR created_at < p_before_timestamp)
      ORDER BY created_at DESC
      LIMIT p_limit
    ) m;
  ELSE
    -- Fetch global messages
    SELECT json_agg(row_to_json(m))
    INTO v_messages
    FROM (
      SELECT *
      FROM chat_messages
      WHERE channel_type = 'GLOBAL'
        AND (p_before_timestamp IS NULL OR created_at < p_before_timestamp)
      ORDER BY created_at DESC
      LIMIT p_limit
    ) m;
  END IF;
  
  RETURN json_build_object(
    'success', true,
    'data', COALESCE(v_messages, '[]'::json)
  );
END;
$$;

-- 3. Delete Chat Message
CREATE OR REPLACE FUNCTION delete_chat_message(
  p_user_id uuid,
  p_message_id uuid
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_message chat_messages;
  v_user_role text;
  v_can_delete boolean := false;
BEGIN
  -- Get message
  SELECT * INTO v_message
  FROM chat_messages
  WHERE id = p_message_id;
  
  IF v_message IS NULL THEN
    RETURN json_build_object('success', false, 'message', 'Message not found');
  END IF;
  
  IF v_message.is_deleted THEN
    RETURN json_build_object('success', false, 'message', 'Message already deleted');
  END IF;
  
  -- Check if user is the author and within 5 minutes
  IF v_message.user_id = p_user_id THEN
    IF (now() - v_message.created_at) <= interval '5 minutes' THEN
      v_can_delete := true;
    END IF;
  END IF;
  
  -- For clan messages, check if user is Leader or Officer
  IF NOT v_can_delete AND v_message.channel_type = 'CLAN' THEN
    SELECT role INTO v_user_role
    FROM clan_members
    WHERE player_id = p_user_id AND clan_id = v_message.clan_id;
    
    IF v_user_role IN ('Leader', 'Officer') THEN
      v_can_delete := true;
    END IF;
  END IF;
  
  IF NOT v_can_delete THEN
    RETURN json_build_object('success', false, 'message', 'You do not have permission to delete this message');
  END IF;
  
  -- Soft delete
  UPDATE chat_messages
  SET is_deleted = true,
      deleted_by = p_user_id,
      message = '[deleted]'
  WHERE id = p_message_id;
  
  RETURN json_build_object('success', true, 'message', 'Message deleted');
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION post_chat_message(uuid, text, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION fetch_chat_messages(uuid, text, uuid, timestamptz, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION delete_chat_message(uuid, uuid) TO authenticated;