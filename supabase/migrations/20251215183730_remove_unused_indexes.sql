/*
  # Remove Truly Unused Indexes
  
  1. Changes
    - Remove indexes that are genuinely not needed
    - Keep indexes that will be used by application queries
  
  2. Rationale
    - dm_user1/user2 indexes: Redundant with composite index on (channel, dm_user1_id, dm_user2_id)
    - deleted_by index: Not used in queries (deletion is rare administrative action)
    - invited_by index: Not queried frequently enough to warrant index
    - Some report/log indexes: These tables are small and don't need all indexes
    
  3. Kept Indexes
    - Username, faction indexes: Used in player lookups
    - Created_at indexes: Used for sorting/pagination
    - Foreign key indexes: Essential for join performance
*/

-- Remove redundant DM user indexes (composite index handles these)
DROP INDEX IF EXISTS idx_chat_messages_dm_user1;
DROP INDEX IF EXISTS idx_chat_messages_dm_user2;

-- Remove rarely-used administrative action indexes
DROP INDEX IF EXISTS idx_chat_messages_deleted_by;
DROP INDEX IF EXISTS idx_clan_invites_invited_by;
DROP INDEX IF EXISTS idx_game_rules_updated_by;

-- Remove report table indexes (these tables are typically small)
DROP INDEX IF EXISTS idx_dm_reports_reported_user_id;
DROP INDEX IF EXISTS idx_dm_reports_reporter_id;

-- Note: Keeping most other indexes as they are needed for:
-- - Player lookups (username, faction, is_admin)
-- - Log sorting (created_at indexes)
-- - Foreign key joins (clan_id, player_id indexes)
-- - Query filtering (action_type, event_type indexes)