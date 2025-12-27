/*
  # Add GOLD_TRANSFER to Action Logs Constraint

  1. Changes
    - Add 'GOLD_TRANSFER' and 'protection_ended' to the action_logs check constraint
    - This action type is used when players transfer gold to each other

  2. Notes
    - Ensures that gold transfer actions can be logged properly
    - Also includes protection_ended which was missing from constraint
*/

-- Drop the old constraint
ALTER TABLE action_logs DROP CONSTRAINT IF EXISTS action_logs_action_type_check;

-- Add new constraint with GOLD_TRANSFER and protection_ended included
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
  'protection_ended',
  'upgrade_halls',
  'upgrade_walls',
  'upgrade_barracks',
  'upgrade_temple',
  'upgrade_workshop',
  'upgrade_market',
  'GOLD_TRANSFER'
));
