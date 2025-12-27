/*
  # Fix Unread Message Counts Function

  ## Changes
  - Fix `get_unread_message_counts()` to use correct column name
  - Change `cm.sender_id` to `cm.user_id` (the actual column in chat_messages table)
  - Fix `mark_messages_as_read()` to use correct column name as well

  ## Security
  - Maintains existing security model (SECURITY DEFINER with auth checks)
*/

-- Fix get_unread_message_counts to use correct column name
CREATE OR REPLACE FUNCTION get_unread_message_counts()
RETURNS TABLE (
  sender_id uuid,
  sender_username text,
  unread_count bigint,
  last_message_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    cm.user_id as sender_id,
    p.username as sender_username,
    COUNT(*) as unread_count,
    MAX(cm.created_at) as last_message_at
  FROM chat_messages cm
  INNER JOIN players p ON p.id = cm.user_id
  WHERE cm.recipient_id = auth.uid()
    AND cm.read_at IS NULL
  GROUP BY cm.user_id, p.username
  ORDER BY MAX(cm.created_at) DESC;
END;
$$;

-- Fix mark_messages_as_read to use correct column name  
CREATE OR REPLACE FUNCTION mark_messages_as_read(sender_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE chat_messages
  SET read_at = NOW()
  WHERE recipient_id = auth.uid()
    AND user_id = sender_user_id
    AND read_at IS NULL;
END;
$$;