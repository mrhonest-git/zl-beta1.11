/*
  # Add XP Delta Column to Action Logs

  ## Overview
  Adds the xp_delta column to action_logs table to track XP gains/losses
  from all actions, making it consistent with other delta tracking columns.

  ## Changes
  - Add xp_delta INTEGER column with default 0
  - This tracks XP changes from quests, PvP, and other activities

  ## Security
  - No security changes needed
*/

-- Add xp_delta column if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'action_logs' AND column_name = 'xp_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN xp_delta INTEGER DEFAULT 0;
  END IF;
END $$;
