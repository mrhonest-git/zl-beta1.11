/*
  # Create Admin Moderation System

  1. New Columns
    - `players.is_admin` (boolean, default false) - Identifies admin users
    - `players.chat_muted` (boolean, default false) - Mutes user from clan chat

  2. New Tables
    - `admin_logs`
      - `id` (uuid, primary key)
      - `admin_id` (uuid, references players) - Admin who performed action
      - `target_user_id` (uuid, references players) - Target of the action
      - `action_type` (text) - Type of action performed
      - `reason` (text) - Reason for the action
      - `details` (jsonb) - Additional action details
      - `created_at` (timestamptz)

  3. Security
    - Enable RLS on `admin_logs` table
    - Only admins can read admin logs
    - Admin logs are inserted via RPC functions only
    - Update `dm_reports` RLS to allow admins to read reports

  4. Notes
    - Admin actions do not generate public logs or notifications
    - Admins cannot browse arbitrary DMs unless reported
    - All admin actions are logged for accountability
*/

-- Add admin flag and chat mute to players
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'is_admin'
  ) THEN
    ALTER TABLE players ADD COLUMN is_admin boolean DEFAULT false NOT NULL;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'chat_muted'
  ) THEN
    ALTER TABLE players ADD COLUMN chat_muted boolean DEFAULT false NOT NULL;
  END IF;
END $$;

-- Create admin_logs table
CREATE TABLE IF NOT EXISTS admin_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id uuid REFERENCES players(id) ON DELETE SET NULL,
  target_user_id uuid REFERENCES players(id) ON DELETE SET NULL,
  action_type text NOT NULL,
  reason text NOT NULL,
  details jsonb DEFAULT '{}',
  created_at timestamptz DEFAULT now() NOT NULL
);

-- Create index for efficient queries
CREATE INDEX IF NOT EXISTS idx_admin_logs_created_at ON admin_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admin_logs_admin_id ON admin_logs(admin_id);
CREATE INDEX IF NOT EXISTS idx_admin_logs_target_user_id ON admin_logs(target_user_id);

-- Enable RLS on admin_logs
ALTER TABLE admin_logs ENABLE ROW LEVEL SECURITY;

-- Only admins can read admin logs
CREATE POLICY "Admins can read admin logs"
  ON admin_logs FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );

-- Admin logs can only be inserted via RPC functions
CREATE POLICY "Admin logs inserted via RPC only"
  ON admin_logs FOR INSERT
  TO authenticated
  WITH CHECK (false);

-- Update dm_reports RLS to allow admins to read
CREATE POLICY "Admins can read DM reports"
  ON dm_reports FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );