/*
  # Fix get_dm_conversations Function

  Updates the get_dm_conversations function to properly show all conversations
  regardless of read/unread status.

  ## Changes
  - Removes incorrect unread_count calculation from this function
  - Simplifies to just return conversation list with last message
  - Unread counts are handled separately by the unread_message_counts table
*/

CREATE OR REPLACE FUNCTION get_dm_conversations(p_user_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_conversations json;
BEGIN
  -- Get all unique conversations with the most recent message
  SELECT json_agg(row_to_json(conv) ORDER BY last_message_time DESC)
  INTO v_conversations
  FROM (
    SELECT DISTINCT ON (other_user_id)
      other_user_id,
      other_username,
      last_message,
      last_message_time
    FROM (
      SELECT
        CASE
          WHEN cm.user_id = p_user_id THEN cm.recipient_id
          ELSE cm.user_id
        END as other_user_id,
        CASE
          WHEN cm.user_id = p_user_id THEN cm.recipient_username
          ELSE cm.username
        END as other_username,
        cm.message as last_message,
        cm.created_at as last_message_time
      FROM chat_messages cm
      WHERE cm.channel_type = 'DM'
        AND (cm.user_id = p_user_id OR cm.recipient_id = p_user_id)
        AND NOT cm.is_deleted
      ORDER BY cm.created_at DESC
    ) sub
    ORDER BY other_user_id, last_message_time DESC
  ) conv;

  RETURN json_build_object(
    'success', true,
    'data', COALESCE(v_conversations, '[]'::json)
  );
END;
$$;
