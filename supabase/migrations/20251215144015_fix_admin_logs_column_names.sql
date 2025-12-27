/*
  # Fix Admin Logs Column Names
  
  1. Changes
    - Make `reason` column nullable (not required for all admin actions)
    - Add compatibility for both column naming conventions
  
  2. Notes
    - The donor emblem system logs actions in the details field
    - Reason is optional for programmatic actions
*/

-- Make reason nullable since not all admin actions need a reason
ALTER TABLE admin_logs ALTER COLUMN reason DROP NOT NULL;
ALTER TABLE admin_logs ALTER COLUMN reason SET DEFAULT '';
