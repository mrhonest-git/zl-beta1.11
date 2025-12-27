/*
  # Drop Deprecated Protection Functions

  1. Changes
    - Drop old `is_player_protected` function (replaced by `get_protection_status`)
    - Drop old `get_protection_expires_at` function (replaced by `get_protection_status`)

  2. Notes
    - These functions are replaced by the new unified `get_protection_status` function
    - The new system provides comprehensive protection status in a single call
    - All client code has been updated to use the new function
*/

-- Drop old protection functions
DROP FUNCTION IF EXISTS is_player_protected(uuid);
DROP FUNCTION IF EXISTS get_protection_expires_at(uuid);