/*
  # Add Admin Delete Function for Global Chat

  1. New Functions
    - `admin_delete_global_chat_message` - Allows admins to delete any global chat message
  
  2. Security
    - Only admins can delete messages
    - Returns success/error status
*/

-- Function: Admin delete global chat message
CREATE OR REPLACE FUNCTION admin_delete_global_chat_message(p_message_id integer)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player_id uuid;
  v_is_admin boolean;
BEGIN
  -- Get the calling player's ID
  v_player_id := auth.uid();
  
  IF v_player_id IS NULL THEN
    RETURN json_build_object('success', false, 'error', 'Not authenticated');
  END IF;

  -- Check if player is admin
  SELECT is_admin INTO v_is_admin
  FROM players
  WHERE id = v_player_id;

  IF NOT v_is_admin THEN
    RETURN json_build_object('success', false, 'error', 'Only admins can delete messages');
  END IF;

  -- Delete the message
  DELETE FROM global_chat
  WHERE id = p_message_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'error', 'Message not found');
  END IF;

  RETURN json_build_object('success', true);
END;
$$;