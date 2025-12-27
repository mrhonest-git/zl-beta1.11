/*
  # Fix New Player Protection - Level Based Only

  1. Changes
    - Update `is_player_protected` to only check level < 5
    - Remove account age check (72 hours)
    - Protection now ends immediately upon reaching level 5
    - Update `get_protection_expires_at` to return NULL for level 5+
  
  2. Reason
    - Simplifies protection system
    - Players at level 5+ are ready for full PvP regardless of account age
    - Makes protection status clearer and more predictable
*/

-- ============================================================================
-- HELPER: Check if player is protected (level-based only)
-- ============================================================================
CREATE OR REPLACE FUNCTION is_player_protected(p_player_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  IF v_player IS NULL THEN
    RETURN false;
  END IF;
  
  -- Protected only if level < 5
  RETURN v_player.level < 5;
END;
$$;

-- ============================================================================
-- HELPER: Get protection expiry timestamp (level-based only)
-- ============================================================================
CREATE OR REPLACE FUNCTION get_protection_expires_at(p_player_id uuid)
RETURNS timestamp with time zone
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player record;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id;
  
  IF v_player IS NULL THEN
    RETURN NULL;
  END IF;
  
  -- If already level 5+, no protection
  IF v_player.level >= 5 THEN
    RETURN NULL;
  END IF;
  
  -- Protection active but no specific expiry date (depends on reaching level 5)
  -- Return a far future date to indicate "until level 5"
  RETURN NULL;
END;
$$;
