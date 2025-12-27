/*
  # Add related_target_id Column to World Events

  ## Summary
  Adds the related_target_id column to world_events table to track the target player in PvP events.

  ## Changes
    1. Add related_target_id UUID column (nullable) with foreign key to players
    2. This column references the target/defender in PvP combat events
    3. Add index for performance

  ## Notes
    - This allows world events to reference both the attacker (related_player_id) and defender (related_target_id)
    - Used specifically for PvP combat event logging
*/

-- Add related_target_id column if it doesn't exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'world_events' AND column_name = 'related_target_id'
  ) THEN
    ALTER TABLE world_events ADD COLUMN related_target_id UUID REFERENCES players(id) ON DELETE SET NULL;
  END IF;
END $$;

-- Create index for performance if it doesn't exist
CREATE INDEX IF NOT EXISTS idx_world_events_target ON world_events(related_target_id);
