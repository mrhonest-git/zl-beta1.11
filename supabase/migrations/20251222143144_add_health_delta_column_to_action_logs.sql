/*
  # Add health_delta Column to Action Logs

  ## Summary
  Adds the health_delta column to action_logs table to track health changes from PvP and other combat actions.

  ## Changes
    1. Add health_delta INTEGER column with default 0
    2. This column tracks health changes (damage taken or healed)

  ## Notes
    - The table already has hp_delta, but some functions use health_delta
    - This adds health_delta to match what the PvP functions expect
    - No data migration needed as this is a new column
*/

-- Add health_delta column if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'action_logs' AND column_name = 'health_delta'
  ) THEN
    ALTER TABLE action_logs ADD COLUMN health_delta INTEGER DEFAULT 0;
  END IF;
END $$;
