/*
  # Add Missing Foreign Key Indexes

  1. Performance Improvements
    - Add indexes on all foreign key columns that don't have covering indexes
    - Improves query performance for joins and foreign key lookups
  
  2. Indexes Added
    - battle_logs: winner_id
    - chat_messages: deleted_by
    - clan_invites: invited_by
    - clans: leader_id
    - dm_blocks: blocked_id
    - dm_rate_limits: recipient_id
    - dm_reports: reported_user_id, reporter_id
    - game_rules: updated_by
    - news_posts: created_by
    - players: last_attacked_by
*/

-- Add index on battle_logs.winner_id
CREATE INDEX IF NOT EXISTS idx_battle_logs_winner_id ON battle_logs(winner_id);

-- Add index on chat_messages.deleted_by
CREATE INDEX IF NOT EXISTS idx_chat_messages_deleted_by ON chat_messages(deleted_by);

-- Add index on clan_invites.invited_by
CREATE INDEX IF NOT EXISTS idx_clan_invites_invited_by ON clan_invites(invited_by);

-- Add index on clans.leader_id
CREATE INDEX IF NOT EXISTS idx_clans_leader_id ON clans(leader_id);

-- Add index on dm_blocks.blocked_id
CREATE INDEX IF NOT EXISTS idx_dm_blocks_blocked_id ON dm_blocks(blocked_id);

-- Add index on dm_rate_limits.recipient_id
CREATE INDEX IF NOT EXISTS idx_dm_rate_limits_recipient_id ON dm_rate_limits(recipient_id);

-- Add index on dm_reports.reported_user_id
CREATE INDEX IF NOT EXISTS idx_dm_reports_reported_user_id ON dm_reports(reported_user_id);

-- Add index on dm_reports.reporter_id
CREATE INDEX IF NOT EXISTS idx_dm_reports_reporter_id ON dm_reports(reporter_id);

-- Add index on game_rules.updated_by
CREATE INDEX IF NOT EXISTS idx_game_rules_updated_by ON game_rules(updated_by);

-- Add index on news_posts.created_by
CREATE INDEX IF NOT EXISTS idx_news_posts_created_by ON news_posts(created_by);

-- Add index on players.last_attacked_by
CREATE INDEX IF NOT EXISTS idx_players_last_attacked_by ON players(last_attacked_by);