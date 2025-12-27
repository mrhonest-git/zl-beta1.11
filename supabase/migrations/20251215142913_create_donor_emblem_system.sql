/*
  # Donor Emblem System

  1. Schema Changes
    - Add `is_admin` boolean column to players table (default false)
    - Add `donor_tier` text column to players table (default 'NONE')
    - Both columns are purely cosmetic/administrative
  
  2. Security
    - Users can read is_admin and donor_tier for all profiles
    - Users cannot directly update these columns
    - Only admin RPC functions can modify these fields
  
  3. Notes
    - Donor tiers: NONE, GREEN, ORANGE, RED, PURPLE
    - Emblems are purely cosmetic with no gameplay benefits
    - Admin status grants access to admin panel and functions
*/

-- ============================================================================
-- Add admin and donor tier columns to players table
-- ============================================================================

DO $$
BEGIN
  -- Add is_admin column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'is_admin'
  ) THEN
    ALTER TABLE players ADD COLUMN is_admin boolean DEFAULT false NOT NULL;
  END IF;

  -- Add donor_tier column if it doesn't exist
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'donor_tier'
  ) THEN
    ALTER TABLE players ADD COLUMN donor_tier text DEFAULT 'NONE' NOT NULL;
  END IF;
END $$;

-- Add check constraint for valid donor tiers
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.constraint_column_usage
    WHERE constraint_name = 'valid_donor_tier'
  ) THEN
    ALTER TABLE players ADD CONSTRAINT valid_donor_tier 
      CHECK (donor_tier IN ('NONE', 'GREEN', 'ORANGE', 'RED', 'PURPLE'));
  END IF;
END $$;

-- Create index for admin lookups
CREATE INDEX IF NOT EXISTS idx_players_is_admin ON players(is_admin) WHERE is_admin = true;

-- ============================================================================
-- Update RLS policies to allow reading admin status and donor tier
-- ============================================================================

-- Drop existing policies if they exist and recreate with new columns
DROP POLICY IF EXISTS "Players can view all profiles" ON players;

CREATE POLICY "Players can view all profiles"
  ON players FOR SELECT
  TO authenticated
  USING (true);

-- Ensure users cannot directly update is_admin or donor_tier
DROP POLICY IF EXISTS "Players can update own profile" ON players;

CREATE POLICY "Players can update own profile"
  ON players FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (
    auth.uid() = id 
    AND is_admin = (SELECT is_admin FROM players WHERE id = auth.uid())
    AND donor_tier = (SELECT donor_tier FROM players WHERE id = auth.uid())
  );
