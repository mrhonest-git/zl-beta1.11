/*
  # Fix Action Logs Constraint - Add upkeep

  1. Changes
    - Add 'upkeep' to the action_logs check constraint
    - This action type is used for daily upkeep deductions

  2. Notes
    - Fixes "violates check constraint action_logs_action_type_check" error
    - Upkeep actions are logged by the apply_daily_upkeep function
*/

-- Drop the old constraint
ALTER TABLE action_logs DROP CONSTRAINT IF EXISTS action_logs_action_type_check;

-- Add new constraint with upkeep included
ALTER TABLE action_logs ADD CONSTRAINT action_logs_action_type_check 
CHECK (action_type IN (
  'work',
  'gather',
  'train',
  'quest',
  'pvp_attack',
  'pvp_defend',
  'heal',
  'upkeep',
  'upgrade_halls',
  'upgrade_walls',
  'upgrade_barracks',
  'upgrade_temple',
  'upgrade_workshop',
  'upgrade_market'
));