/*
  # Fix Security Issues - Indexes, RLS, and Function Configuration
  
  1. Add Missing Foreign Key Indexes
    - chat_messages: deleted_by, recipient_id
    - clan_invites: invited_by
    - dm_reports: reported_user_id, reporter_id
    - game_rules: updated_by
  
  2. Remove Unused Indexes
    - Removes indexes that are not being used to reduce maintenance overhead
    - Only keeps indexes that improve actual query performance
  
  3. Fix RLS Policy Performance
    - Updates chat_messages RLS policy to use (select auth.uid())
    - This prevents re-evaluation for each row
  
  4. Fix Function Search Path
    - Sets SEARCH_PATH for apply_health_regen to prevent mutable search path issue
  
  5. Notes
    - Auth DB Connection Strategy: Configure in Supabase Dashboard > Settings > Database
    - Leaked Password Protection: Configure in Supabase Dashboard > Auth > Settings
*/

-- ============================================================================
-- ADD MISSING FOREIGN KEY INDEXES
-- ============================================================================

-- chat_messages indexes
CREATE INDEX IF NOT EXISTS idx_chat_messages_deleted_by 
  ON chat_messages(deleted_by) 
  WHERE deleted_by IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_chat_messages_recipient_id 
  ON chat_messages(recipient_id) 
  WHERE recipient_id IS NOT NULL;

-- clan_invites indexes
CREATE INDEX IF NOT EXISTS idx_clan_invites_invited_by 
  ON clan_invites(invited_by);

-- dm_reports indexes
CREATE INDEX IF NOT EXISTS idx_dm_reports_reported_user_id 
  ON dm_reports(reported_user_id);

CREATE INDEX IF NOT EXISTS idx_dm_reports_reporter_id 
  ON dm_reports(reporter_id);

-- game_rules indexes
CREATE INDEX IF NOT EXISTS idx_game_rules_updated_by 
  ON game_rules(updated_by) 
  WHERE updated_by IS NOT NULL;

-- ============================================================================
-- REMOVE UNUSED INDEXES
-- ============================================================================

-- Players table unused indexes
DROP INDEX IF EXISTS idx_players_username;
DROP INDEX IF EXISTS idx_players_faction;
DROP INDEX IF EXISTS idx_players_is_admin;
DROP INDEX IF EXISTS idx_players_last_attacked_by;

-- Battle logs unused indexes
DROP INDEX IF EXISTS idx_battle_logs_created;
DROP INDEX IF EXISTS idx_battle_logs_winner_id;

-- Action logs unused indexes
DROP INDEX IF EXISTS idx_action_logs_action_type;

-- Clan related unused indexes
DROP INDEX IF EXISTS idx_clan_members_clan_id;
DROP INDEX IF EXISTS idx_clan_logs_clan_id;
DROP INDEX IF EXISTS idx_clan_logs_created_at;
DROP INDEX IF EXISTS idx_clan_invites_player_id;
DROP INDEX IF EXISTS idx_clan_invites_clan_id;
DROP INDEX IF EXISTS idx_clans_leader_id;

-- Chat related unused indexes
DROP INDEX IF EXISTS idx_chat_messages_created_at;
DROP INDEX IF EXISTS idx_chat_messages_channel_clan;

-- World events unused indexes
DROP INDEX IF EXISTS idx_world_events_type;
DROP INDEX IF EXISTS idx_world_events_player;
DROP INDEX IF EXISTS idx_world_events_clan;

-- DM related unused indexes
DROP INDEX IF EXISTS idx_dm_rate_limits_sender_recipient;
DROP INDEX IF EXISTS idx_dm_rate_limits_sender_hourly;
DROP INDEX IF EXISTS idx_dm_rate_limits_recipient_id;
DROP INDEX IF EXISTS idx_dm_blocks_blocked_id;

-- Admin logs unused indexes
DROP INDEX IF EXISTS idx_admin_logs_admin_id;
DROP INDEX IF EXISTS idx_admin_logs_target_user_id;

-- News posts unused indexes
DROP INDEX IF EXISTS idx_news_posts_created_at;
DROP INDEX IF EXISTS idx_news_posts_created_by;

-- Global chat unused indexes
DROP INDEX IF EXISTS idx_global_chat_player_id;

-- ============================================================================
-- FIX RLS POLICY PERFORMANCE
-- ============================================================================

-- Drop and recreate the chat_messages RLS policy with optimized auth.uid() call
DROP POLICY IF EXISTS "Users can view accessible messages" ON chat_messages;

CREATE POLICY "Users can view accessible messages"
  ON chat_messages
  FOR SELECT
  TO authenticated
  USING (
    user_id = (select auth.uid())
    OR (
      channel_type = 'CLAN'
      AND clan_id IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM clan_members
        WHERE clan_members.clan_id = chat_messages.clan_id
        AND clan_members.player_id = (select auth.uid())
      )
    )
    OR (
      channel_type = 'DM'
      AND (user_id = (select auth.uid()) OR recipient_id = (select auth.uid()))
    )
    OR channel_type = 'GLOBAL'
  );

-- ============================================================================
-- FIX FUNCTION SEARCH PATH
-- ============================================================================

CREATE OR REPLACE FUNCTION apply_health_regen(player_uuid UUID)
RETURNS players
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  player_record players;
  elapsed_hours NUMERIC;
  base_health_to_add NUMERIC;
  health_to_add INTEGER;
  hours_passed INTEGER;
  new_health INTEGER;
  new_last_health_regen_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  -- If health is already maxed, re-fetch to get latest data (including turn regen)
  IF player_record.health >= player_record.max_health THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  elapsed_hours := EXTRACT(EPOCH FROM (NOW() - player_record.last_health_regen_at)) / 3600;
  
  hours_passed := FLOOR(elapsed_hours)::INTEGER;
  
  IF hours_passed <= 0 THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  -- Apply god modifier (Hermes gets +50% health regen)
  base_health_to_add := apply_god_modifiers(player_record.faction, 'health_regen', hours_passed::NUMERIC);
  health_to_add := FLOOR(LEAST(base_health_to_add, player_record.max_health - player_record.health))::INTEGER;
  
  IF health_to_add <= 0 THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  new_health := LEAST(player_record.health + health_to_add, player_record.max_health);
  
  new_last_health_regen_at := player_record.last_health_regen_at + (hours_passed * INTERVAL '1 hour');
  
  UPDATE players
  SET 
    health = new_health,
    last_health_regen_at = new_last_health_regen_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$;

GRANT EXECUTE ON FUNCTION apply_health_regen(uuid) TO authenticated;
