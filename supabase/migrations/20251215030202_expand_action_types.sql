/*
  # Expand Action Types

  1. Changes
    - Update action_logs check constraint to include all game actions
    - Add heal, upgrade_halls, upgrade_walls, and other sanctuary actions

  2. Notes
    - Fixes "violates check constraint action_logs_action_type_check" error
    - Allows logging of all player actions
*/

-- Drop the old constraint
ALTER TABLE action_logs DROP CONSTRAINT IF EXISTS action_logs_action_type_check;

-- Add new constraint with all action types
ALTER TABLE action_logs ADD CONSTRAINT action_logs_action_type_check 
CHECK (action_type IN (
  'work',
  'gather',
  'train',
  'quest',
  'pvp_attack',
  'heal',
  'upgrade_halls',
  'upgrade_walls',
  'upgrade_barracks',
  'upgrade_temple',
  'upgrade_workshop',
  'upgrade_market'
));