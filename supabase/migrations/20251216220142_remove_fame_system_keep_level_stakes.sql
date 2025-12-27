/*
  # Remove Fame System - Keep Level-Based Stakes

  1. Overview
    - Removes fame stat and related tracking
    - Drops pvp_fame_log and clan_pvp_contributions tables
    - Keeps level-based loot scaling and impact levels
    - Simplifies PvP to focus on gold/resources and world influence

  2. Changes
    - Drop fame column from players
    - Drop pvp_fame_log table
    - Drop clan_pvp_contributions table
    - Keep win/loss tracking and legendary victories for statistics
    - Keep most_valuable_victory for bragging rights

  3. What Stays
    - Level-based loot percentages (10-30% gold scaling)
    - Impact levels (skirmish/minor/notable/major)
    - Win/loss tracking
    - Legendary victory counting
    - World events for high-level battles
*/

-- Drop fame-related functions
DROP FUNCTION IF EXISTS get_fame_leaderboard(INTEGER);
DROP FUNCTION IF EXISTS get_pvp_statistics(UUID);
DROP FUNCTION IF EXISTS get_clan_pvp_contributions(UUID, INTEGER);
DROP FUNCTION IF EXISTS get_player_fame_history(UUID, INTEGER);

-- Drop fame tables
DROP TABLE IF EXISTS pvp_fame_log CASCADE;
DROP TABLE IF EXISTS clan_pvp_contributions CASCADE;

-- Remove fame column from players
ALTER TABLE players DROP COLUMN IF EXISTS fame;

-- Keep these columns (they're still useful for statistics):
-- - total_pvp_wins
-- - total_pvp_losses
-- - legendary_victories
-- - most_valuable_victory
