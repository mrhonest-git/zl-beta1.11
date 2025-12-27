/*
  # Create Notification System

  1. New Tables
    - `notifications`
      - `id` (uuid, primary key)
      - `player_id` (uuid, foreign key to players)
      - `notification_type` (text) - type of notification
      - `title` (text) - notification title
      - `message` (text) - notification message
      - `action_type` (text) - type of action (e.g., 'war_respond', 'clan_invite')
      - `action_data` (jsonb) - data needed for the action
      - `is_read` (boolean) - whether notification has been read
      - `is_dismissed` (boolean) - whether notification has been dismissed
      - `expires_at` (timestamptz) - when notification expires (optional)
      - `created_at` (timestamptz)

  2. Security
    - Enable RLS on notifications table
    - Users can only see their own notifications
    - Users can update their own notifications (mark as read/dismissed)

  3. Indexes
    - Index on player_id for fast lookup
    - Index on created_at for sorting
    - Index on is_dismissed for filtering
*/

-- Create notifications table
CREATE TABLE IF NOT EXISTS notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  notification_type text NOT NULL,
  title text NOT NULL,
  message text NOT NULL,
  action_type text,
  action_data jsonb DEFAULT '{}'::jsonb,
  is_read boolean DEFAULT false,
  is_dismissed boolean DEFAULT false,
  expires_at timestamptz,
  created_at timestamptz DEFAULT now()
);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_notifications_player_id ON notifications(player_id);
CREATE INDEX IF NOT EXISTS idx_notifications_created_at ON notifications(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_dismissed ON notifications(is_dismissed) WHERE is_dismissed = false;
CREATE INDEX IF NOT EXISTS idx_notifications_expires ON notifications(expires_at) WHERE expires_at IS NOT NULL;

-- Enable RLS
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Users can view own notifications"
  ON notifications FOR SELECT
  TO authenticated
  USING (player_id = auth.uid());

CREATE POLICY "Users can update own notifications"
  ON notifications FOR UPDATE
  TO authenticated
  USING (player_id = auth.uid())
  WITH CHECK (player_id = auth.uid());

CREATE POLICY "Users can delete own notifications"
  ON notifications FOR DELETE
  TO authenticated
  USING (player_id = auth.uid());

-- ============================================================================
-- RPC FUNCTIONS
-- ============================================================================

-- Get active notifications for a player
CREATE OR REPLACE FUNCTION get_player_notifications(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_notifications jsonb;
BEGIN
  -- Get all non-dismissed, non-expired notifications
  SELECT jsonb_agg(
    jsonb_build_object(
      'id', n.id,
      'type', n.notification_type,
      'title', n.title,
      'message', n.message,
      'action_type', n.action_type,
      'action_data', n.action_data,
      'is_read', n.is_read,
      'created_at', n.created_at,
      'expires_at', n.expires_at
    )
    ORDER BY n.created_at DESC
  ) INTO v_notifications
  FROM notifications n
  WHERE n.player_id = p_player_id
    AND n.is_dismissed = false
    AND (n.expires_at IS NULL OR n.expires_at > now());

  RETURN COALESCE(v_notifications, '[]'::jsonb);
END;
$$;

-- Mark notification as read
CREATE OR REPLACE FUNCTION mark_notification_read(
  p_player_id uuid,
  p_notification_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE notifications
  SET is_read = true
  WHERE id = p_notification_id
    AND player_id = p_player_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Notification not found';
  END IF;

  RETURN jsonb_build_object('success', true);
END;
$$;

-- Dismiss notification
CREATE OR REPLACE FUNCTION dismiss_notification(
  p_player_id uuid,
  p_notification_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE notifications
  SET is_dismissed = true
  WHERE id = p_notification_id
    AND player_id = p_player_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Notification not found';
  END IF;

  RETURN jsonb_build_object('success', true);
END;
$$;

-- Create a notification (internal use)
CREATE OR REPLACE FUNCTION create_notification(
  p_player_id uuid,
  p_type text,
  p_title text,
  p_message text,
  p_action_type text DEFAULT NULL,
  p_action_data jsonb DEFAULT '{}'::jsonb,
  p_expires_at timestamptz DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_notification_id uuid;
BEGIN
  INSERT INTO notifications (
    player_id,
    notification_type,
    title,
    message,
    action_type,
    action_data,
    expires_at
  )
  VALUES (
    p_player_id,
    p_type,
    p_title,
    p_message,
    p_action_type,
    p_action_data,
    p_expires_at
  )
  RETURNING id INTO v_notification_id;

  RETURN v_notification_id;
END;
$$;

-- Clean up expired notifications (should be run periodically)
CREATE OR REPLACE FUNCTION cleanup_expired_notifications()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted_count integer;
BEGIN
  DELETE FROM notifications
  WHERE expires_at IS NOT NULL
    AND expires_at < now();

  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;
  RETURN v_deleted_count;
END;
$$;