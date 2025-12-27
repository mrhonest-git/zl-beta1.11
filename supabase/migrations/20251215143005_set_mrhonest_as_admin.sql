/*
  # Set mrhonest as Administrator

  1. Changes
    - Grant admin privileges to user with username 'mrhonest'
    - Safe operation: only updates if user exists
  
  2. Notes
    - If 'mrhonest' account doesn't exist yet, create it first
    - This migration can be run multiple times safely
*/

-- ============================================================================
-- Grant admin privileges to mrhonest
-- ============================================================================

DO $$
DECLARE
  v_player_id uuid;
BEGIN
  -- Find player with username 'mrhonest' (case-insensitive)
  SELECT id INTO v_player_id 
  FROM players 
  WHERE LOWER(username) = 'mrhonest';
  
  -- If found, grant admin privileges
  IF v_player_id IS NOT NULL THEN
    UPDATE players
    SET is_admin = true
    WHERE id = v_player_id;
    
    RAISE NOTICE 'Admin privileges granted to mrhonest';
  ELSE
    RAISE NOTICE 'User "mrhonest" not found. Create the account first, then re-run this migration.';
  END IF;
END $$;
