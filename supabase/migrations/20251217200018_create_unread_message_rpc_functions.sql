/*
  # Create Unread Message RPC Functions

  1. New Functions
    - `get_unread_message_counts()` - Returns unread message counts grouped by sender
    - `mark_messages_as_read(sender_user_id)` - Marks all messages from a specific sender as read
    - `search_users_for_messaging(search_query)` - Search for users by username to message
    
  2. Security
    - All functions require authentication
    - Users can only see their own unread counts
    - Users can only mark their own received messages as read
*/

-- Get unread message counts grouped by sender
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
    cm.sender_id,
    p.username as sender_username,
    COUNT(*) as unread_count,
    MAX(cm.created_at) as last_message_at
  FROM chat_messages cm
  INNER JOIN players p ON p.id = cm.sender_id
  WHERE cm.recipient_id = auth.uid()
    AND cm.read_at IS NULL
  GROUP BY cm.sender_id, p.username
  ORDER BY MAX(cm.created_at) DESC;
END;
$$;

-- Mark all messages from a specific sender as read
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
    AND sender_id = sender_user_id
    AND read_at IS NULL;
END;
$$;

-- Search for users by username to compose messages
CREATE OR REPLACE FUNCTION search_users_for_messaging(search_query text)
RETURNS TABLE (
  user_id uuid,
  username text,
  player_level int,
  is_online boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    p.id as user_id,
    p.username,
    p.player_level,
    (p.last_action > NOW() - INTERVAL '5 minutes') as is_online
  FROM players p
  WHERE p.id != auth.uid()
    AND LOWER(p.username) LIKE LOWER('%' || search_query || '%')
  ORDER BY 
    (p.last_action > NOW() - INTERVAL '5 minutes') DESC,
    p.username ASC
  LIMIT 20;
END;
$$;