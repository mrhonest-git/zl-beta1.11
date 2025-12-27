/*
  # Add Unread Message Tracking

  1. Changes
    - Add `read_at` timestamp column to `chat_messages` table
    - Create index on `read_at` for efficient unread queries
    - Add RLS policy for marking messages as read
    
  2. New Functionality
    - Users can track which messages they've read
    - Messages are unread by default (read_at is NULL)
    - Recipients can mark messages as read by updating read_at timestamp
*/

-- Add read_at column to track message read status
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'chat_messages' AND column_name = 'read_at'
  ) THEN
    ALTER TABLE chat_messages ADD COLUMN read_at timestamptz DEFAULT NULL;
  END IF;
END $$;

-- Create index for efficient unread message queries
CREATE INDEX IF NOT EXISTS idx_chat_messages_read_at ON chat_messages(recipient_id, read_at) WHERE read_at IS NULL;

-- Add policy for recipients to mark messages as read
DROP POLICY IF EXISTS "Recipients can mark messages as read" ON chat_messages;
CREATE POLICY "Recipients can mark messages as read"
  ON chat_messages
  FOR UPDATE
  TO authenticated
  USING (recipient_id = auth.uid())
  WITH CHECK (recipient_id = auth.uid());