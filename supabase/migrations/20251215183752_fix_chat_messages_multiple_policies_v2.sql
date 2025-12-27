/*
  # Fix Multiple Permissive Policies on chat_messages
  
  1. Changes
    - Drop existing permissive SELECT policies on chat_messages
    - Create a single comprehensive SELECT policy
  
  2. Security
    - Prevents unintended access from overlapping policies
    - Maintains all legitimate access patterns
*/

-- Drop existing permissive SELECT policies
DROP POLICY IF EXISTS "Clan members can view their clan chat" ON chat_messages;
DROP POLICY IF EXISTS "Users can view their DMs" ON chat_messages;

-- Create single comprehensive SELECT policy
CREATE POLICY "Users can view accessible messages" ON chat_messages
  FOR SELECT
  TO authenticated
  USING (
    -- User can view their own messages
    user_id = auth.uid()
    OR
    -- User can view clan chat if they're a clan member
    (
      channel_type = 'CLAN' 
      AND clan_id IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM clan_members
        WHERE clan_members.clan_id = chat_messages.clan_id
        AND clan_members.player_id = auth.uid()
      )
    )
    OR
    -- User can view DMs where they are sender or recipient
    (
      channel_type = 'DM'
      AND (user_id = auth.uid() OR recipient_id = auth.uid())
    )
    OR
    -- User can view global chat
    channel_type = 'GLOBAL'
  );