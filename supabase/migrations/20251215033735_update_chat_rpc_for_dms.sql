/*
  # Update Chat RPC Functions for DM System

  ## Overview
  Replace global chat RPC logic with direct messaging support.

  ## Functions Updated
    1. `post_chat_message` - Now supports DM with recipient
    2. `fetch_chat_messages` - Fetch DMs between two users or clan messages
    3. `get_dm_conversations` - Get list of users you've messaged with
*/

-- Update post_chat_message to support DMs
CREATE OR REPLACE FUNCTION post_chat_message(
  p_user_id uuid,
  p_channel_type text,
  p_clan_id uuid DEFAULT NULL,
  p_message text DEFAULT '',
  p_recipient_id uuid DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_username text;
  v_clan_name text;
  v_recipient_username text;
  v_is_clan_member boolean;
  v_cleaned_message text;
  v_new_message chat_messages;
BEGIN
  -- Verify channel type
  IF p_channel_type NOT IN ('CLAN', 'DM') THEN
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
  
  -- Handle DM channel
  IF p_channel_type = 'DM' THEN
    IF p_recipient_id IS NULL THEN
      RETURN json_build_object('success', false, 'message', 'Recipient required for DM');
    END IF;
    
    IF p_recipient_id = p_user_id THEN
      RETURN json_build_object('success', false, 'message', 'Cannot send DM to yourself');
    END IF;
    
    -- Get recipient username
    SELECT username INTO v_recipient_username
    FROM players
    WHERE id = p_recipient_id;
    
    IF v_recipient_username IS NULL THEN
      RETURN json_build_object('success', false, 'message', 'Recipient not found');
    END IF;
    
    -- Insert DM
    INSERT INTO chat_messages (user_id, username, recipient_id, recipient_username, channel_type, message)
    VALUES (p_user_id, v_username, p_recipient_id, v_recipient_username, 'DM', v_cleaned_message)
    RETURNING * INTO v_new_message;
    
  -- Handle CLAN channel
  ELSIF p_channel_type = 'CLAN' THEN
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
    
    -- Insert clan message
    INSERT INTO chat_messages (user_id, username, clan_name, channel_type, clan_id, message)
    VALUES (p_user_id, v_username, v_clan_name, 'CLAN', p_clan_id, v_cleaned_message)
    RETURNING * INTO v_new_message;
  END IF;
  
  RETURN json_build_object(
    'success', true,
    'message', 'Message posted',
    'data', row_to_json(v_new_message)
  );
END;
$$;

-- Update fetch_chat_messages to support DMs
CREATE OR REPLACE FUNCTION fetch_chat_messages(
  p_user_id uuid,
  p_channel_type text,
  p_clan_id uuid DEFAULT NULL,
  p_before_timestamp timestamptz DEFAULT NULL,
  p_limit integer DEFAULT 50,
  p_other_user_id uuid DEFAULT NULL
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
  IF p_channel_type NOT IN ('CLAN', 'DM') THEN
    RETURN json_build_object('success', false, 'message', 'Invalid channel type');
  END IF;
  
  -- Limit validation
  IF p_limit > 100 THEN
    p_limit := 100;
  END IF;
  
  -- Handle DM channel
  IF p_channel_type = 'DM' THEN
    IF p_other_user_id IS NULL THEN
      RETURN json_build_object('success', false, 'message', 'Other user ID required for DM');
    END IF;
    
    -- Fetch DMs between two users
    SELECT json_agg(row_to_json(m))
    INTO v_messages
    FROM (
      SELECT *
      FROM chat_messages
      WHERE channel_type = 'DM'
        AND (
          (user_id = p_user_id AND recipient_id = p_other_user_id)
          OR (user_id = p_other_user_id AND recipient_id = p_user_id)
        )
        AND (p_before_timestamp IS NULL OR created_at < p_before_timestamp)
      ORDER BY created_at DESC
      LIMIT p_limit
    ) m;
    
  -- Handle CLAN channel
  ELSIF p_channel_type = 'CLAN' THEN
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
  END IF;
  
  RETURN json_build_object(
    'success', true,
    'data', COALESCE(v_messages, '[]'::json)
  );
END;
$$;

-- Get list of DM conversations
CREATE OR REPLACE FUNCTION get_dm_conversations(p_user_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_conversations json;
BEGIN
  SELECT json_agg(row_to_json(conv))
  INTO v_conversations
  FROM (
    SELECT DISTINCT ON (other_user_id)
      other_user_id,
      other_username,
      last_message,
      last_message_time,
      unread_count
    FROM (
      SELECT 
        CASE 
          WHEN user_id = p_user_id THEN recipient_id 
          ELSE user_id 
        END as other_user_id,
        CASE 
          WHEN user_id = p_user_id THEN recipient_username 
          ELSE username 
        END as other_username,
        message as last_message,
        created_at as last_message_time,
        CASE 
          WHEN recipient_id = p_user_id THEN 1 
          ELSE 0 
        END as unread_count
      FROM chat_messages
      WHERE channel_type = 'DM'
        AND (user_id = p_user_id OR recipient_id = p_user_id)
        AND NOT is_deleted
      ORDER BY created_at DESC
    ) sub
    ORDER BY other_user_id, last_message_time DESC
  ) conv
  ORDER BY last_message_time DESC;
  
  RETURN json_build_object(
    'success', true,
    'data', COALESCE(v_conversations, '[]'::json)
  );
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION post_chat_message(uuid, text, uuid, text, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION fetch_chat_messages(uuid, text, uuid, timestamptz, integer, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION get_dm_conversations(uuid) TO authenticated;