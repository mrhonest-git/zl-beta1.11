/*
  # Drop Old PvP Function

  1. Changes
    - Drop the old 2-parameter version of action_pvp_attack
    - Keep only the new 3-parameter version with battle_seed

  2. Security
    - No security changes
*/

-- Drop the old 2-parameter version
DROP FUNCTION IF EXISTS action_pvp_attack(uuid, uuid);

-- The 3-parameter version will remain:
-- action_pvp_attack(p_attacker_id uuid, p_target_id uuid, p_battle_seed text)
