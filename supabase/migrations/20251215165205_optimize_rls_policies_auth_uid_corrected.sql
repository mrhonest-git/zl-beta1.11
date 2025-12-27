/*
  # Optimize RLS Policies with Auth UID Subqueries - Corrected

  1. Performance Improvements
    - Replace `auth.uid()` with `(select auth.uid())` in RLS policies
    - Prevents re-evaluation of auth.uid() for each row
    - Significantly improves query performance at scale
  
  2. Tables Updated
    - players
    - battle_logs
    - action_logs
    - clan_logs
    - clan_invites
    - chat_messages
    - dm_blocks
    - dm_reports
    - global_chat
    - admin_logs
    - game_rules
    - player_rules_acceptance
    - news_posts
*/

-- Players table policies
DROP POLICY IF EXISTS "Players can insert their own profile" ON players;
DROP POLICY IF EXISTS "Players can update only their own profile" ON players;
DROP POLICY IF EXISTS "Players can update own profile" ON players;

CREATE POLICY "Players can insert their own profile"
  ON players FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = id);

CREATE POLICY "Players can update own profile"
  ON players FOR UPDATE
  TO authenticated
  USING ((select auth.uid()) = id)
  WITH CHECK ((select auth.uid()) = id);

-- Battle logs policies
DROP POLICY IF EXISTS "Players can view their own battle logs" ON battle_logs;

CREATE POLICY "Players can view their own battle logs"
  ON battle_logs FOR SELECT
  TO authenticated
  USING ((select auth.uid()) = attacker_id OR (select auth.uid()) = defender_id);

-- Action logs policies
DROP POLICY IF EXISTS "Players can view their own action logs" ON action_logs;
DROP POLICY IF EXISTS "Action logs are created by system" ON action_logs;

CREATE POLICY "Players can view their own action logs"
  ON action_logs FOR SELECT
  TO authenticated
  USING ((select auth.uid()) = player_id);

CREATE POLICY "Action logs are created by system"
  ON action_logs FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = player_id);

-- Clan logs policies
DROP POLICY IF EXISTS "Clan members can view their clan logs" ON clan_logs;

CREATE POLICY "Clan members can view their clan logs"
  ON clan_logs FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = clan_logs.clan_id
      AND clan_members.player_id = (select auth.uid())
    )
  );

-- Clan invites policies
DROP POLICY IF EXISTS "Players can view their own invites" ON clan_invites;

CREATE POLICY "Players can view their own invites"
  ON clan_invites FOR SELECT
  TO authenticated
  USING ((select auth.uid()) = player_id);

-- Chat messages policies
DROP POLICY IF EXISTS "Clan members can view their clan chat" ON chat_messages;
DROP POLICY IF EXISTS "Users can view their DMs" ON chat_messages;

CREATE POLICY "Clan members can view their clan chat"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (
    channel_type = 'CLAN' AND EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = chat_messages.clan_id
      AND clan_members.player_id = (select auth.uid())
    )
  );

CREATE POLICY "Users can view their DMs"
  ON chat_messages FOR SELECT
  TO authenticated
  USING (
    channel_type = 'DM' AND (
      (select auth.uid()) = user_id OR (select auth.uid()) = recipient_id
    )
  );

-- DM blocks policies
DROP POLICY IF EXISTS "Users can view own blocks" ON dm_blocks;
DROP POLICY IF EXISTS "Users can create own blocks" ON dm_blocks;
DROP POLICY IF EXISTS "Users can delete own blocks" ON dm_blocks;

CREATE POLICY "Users can view own blocks"
  ON dm_blocks FOR SELECT
  TO authenticated
  USING ((select auth.uid()) = blocker_id);

CREATE POLICY "Users can create own blocks"
  ON dm_blocks FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = blocker_id);

CREATE POLICY "Users can delete own blocks"
  ON dm_blocks FOR DELETE
  TO authenticated
  USING ((select auth.uid()) = blocker_id);

-- DM reports policies
DROP POLICY IF EXISTS "Users can create reports" ON dm_reports;
DROP POLICY IF EXISTS "Admins can read DM reports" ON dm_reports;

CREATE POLICY "Users can create reports"
  ON dm_reports FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = reporter_id);

CREATE POLICY "Admins can read DM reports"
  ON dm_reports FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );

-- Global chat policies
DROP POLICY IF EXISTS "Authenticated users can send global messages" ON global_chat;

CREATE POLICY "Authenticated users can send global messages"
  ON global_chat FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = player_id);

-- Admin logs policies
DROP POLICY IF EXISTS "Admins can read admin logs" ON admin_logs;

CREATE POLICY "Admins can read admin logs"
  ON admin_logs FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );

-- Game rules policies
DROP POLICY IF EXISTS "Only admins can update rules" ON game_rules;

CREATE POLICY "Only admins can update rules"
  ON game_rules FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );

-- Player rules acceptance policies
DROP POLICY IF EXISTS "Players can read own acceptance" ON player_rules_acceptance;
DROP POLICY IF EXISTS "Players can insert own acceptance" ON player_rules_acceptance;

CREATE POLICY "Players can read own acceptance"
  ON player_rules_acceptance FOR SELECT
  TO authenticated
  USING ((select auth.uid()) = player_id);

CREATE POLICY "Players can insert own acceptance"
  ON player_rules_acceptance FOR INSERT
  TO authenticated
  WITH CHECK ((select auth.uid()) = player_id);

-- News posts policies
DROP POLICY IF EXISTS "Admins can create news posts" ON news_posts;
DROP POLICY IF EXISTS "Admins can update news posts" ON news_posts;
DROP POLICY IF EXISTS "Admins can delete news posts" ON news_posts;

CREATE POLICY "Admins can create news posts"
  ON news_posts FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );

CREATE POLICY "Admins can update news posts"
  ON news_posts FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );

CREATE POLICY "Admins can delete news posts"
  ON news_posts FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = (select auth.uid())
      AND players.is_admin = true
    )
  );