/*
  # Fix Action Logs Constraint - Add pvp_defend

  1. Changes
    - Add 'pvp_defend' to the action_logs check constraint
    - This action type is used when a player is attacked in PvP

  2. Notes
    - Fixes "violates check constraint action_logs_action_type_check" error
    - Defender actions are automatically logged during PvP attacks
*/

-- Drop the old constraint
ALTER TABLE action_logs DROP CONSTRAINT IF EXISTS action_logs_action_type_check;

-- Add new constraint with pvp_defend included
ALTER TABLE action_logs ADD CONSTRAINT action_logs_action_type_check 
CHECK (action_type IN (
  'work',
  'gather',
  'train',
  'quest',
  'pvp_attack',
  'pvp_defend',
  'heal',
  'upgrade_halls',
  'upgrade_walls',
  'upgrade_barracks',
  'upgrade_temple',
  'upgrade_workshop',
  'upgrade_market'
));