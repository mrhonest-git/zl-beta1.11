/*
  # Create Clan War System

  1. New Tables
    - `clan_wars`
      - `id` (uuid, primary key)
      - `attacker_clan_id` (uuid, FK to clans)
      - `defender_clan_id` (uuid, FK to clans)
      - `status` (text) - 'pending', 'active', 'ended'
      - `declared_by` (uuid, FK to players) - who declared the war
      - `declared_at` (timestamptz)
      - `started_at` (timestamptz, nullable)
      - `ended_at` (timestamptz, nullable)
      - `winner_clan_id` (uuid, FK to clans, nullable)
      - `attacker_kills` (integer, default 0)
      - `defender_kills` (integer, default 0)
      - `attacker_score` (integer, default 0) - calculated from kills + other factors
      - `defender_score` (integer, default 0)
      - `war_declaration_message` (text)
      - `end_reason` (text, nullable) - 'victory', 'surrender', 'cancelled'
      - `created_at` (timestamptz)
      - `updated_at` (timestamptz)

    - `clan_war_log`
      - `id` (uuid, primary key)
      - `war_id` (uuid, FK to clan_wars)
      - `attacker_id` (uuid, FK to players)
      - `defender_id` (uuid, FK to players)
      - `attacker_clan_id` (uuid, FK to clans)
      - `defender_clan_id` (uuid, FK to clans)
      - `winner_id` (uuid, FK to players)
      - `damage_dealt` (integer)
      - `xp_gained` (integer)
      - `gold_gained` (integer)
      - `created_at` (timestamptz)

  2. Security
    - Enable RLS on both tables
    - Anyone can view war status
    - Only clan leaders can declare/respond to wars
    - War actions automatically log to clan_war_log

  3. Business Rules
    - A clan can only have ONE active or pending war at a time (as attacker or defender)
    - Both clans must be at least level 2 with 3+ members
    - War declaration costs 1000 gold from clan treasury
    - Defender can accept or decline within 24 hours (auto-declines after)
    - Wars last 7 days or until one side surrenders
    - Winner is determined by score (kills + gold stolen + damage dealt)
    - Winning clan gets reputation boost and portion of losing clan's gold
*/

-- ============================================================================
-- CLAN WARS TABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS clan_wars (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  attacker_clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  defender_clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'ended')),
  declared_by uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  declared_at timestamptz NOT NULL DEFAULT now(),
  started_at timestamptz,
  ended_at timestamptz,
  winner_clan_id uuid REFERENCES clans(id) ON DELETE SET NULL,
  attacker_kills integer NOT NULL DEFAULT 0,
  defender_kills integer NOT NULL DEFAULT 0,
  attacker_score integer NOT NULL DEFAULT 0,
  defender_score integer NOT NULL DEFAULT 0,
  war_declaration_message text NOT NULL DEFAULT '',
  end_reason text CHECK (end_reason IN ('victory', 'surrender', 'cancelled', 'timeout')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT different_clans CHECK (attacker_clan_id != defender_clan_id)
);

CREATE INDEX IF NOT EXISTS idx_clan_wars_attacker ON clan_wars(attacker_clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_wars_defender ON clan_wars(defender_clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_wars_status ON clan_wars(status);
CREATE INDEX IF NOT EXISTS idx_clan_wars_started_at ON clan_wars(started_at) WHERE status = 'active';

-- ============================================================================
-- CLAN WAR LOG TABLE
-- ============================================================================

CREATE TABLE IF NOT EXISTS clan_war_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  war_id uuid NOT NULL REFERENCES clan_wars(id) ON DELETE CASCADE,
  attacker_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  defender_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  attacker_clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  defender_clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  winner_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  damage_dealt integer NOT NULL DEFAULT 0,
  xp_gained integer NOT NULL DEFAULT 0,
  gold_gained integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_clan_war_log_war_id ON clan_war_log(war_id);
CREATE INDEX IF NOT EXISTS idx_clan_war_log_attacker ON clan_war_log(attacker_id);
CREATE INDEX IF NOT EXISTS idx_clan_war_log_defender ON clan_war_log(defender_id);
CREATE INDEX IF NOT EXISTS idx_clan_war_log_created_at ON clan_war_log(created_at DESC);

-- ============================================================================
-- ROW LEVEL SECURITY
-- ============================================================================

ALTER TABLE clan_wars ENABLE ROW LEVEL SECURITY;
ALTER TABLE clan_war_log ENABLE ROW LEVEL SECURITY;

-- Anyone can view wars
CREATE POLICY "Anyone can view clan wars"
  ON clan_wars FOR SELECT
  TO authenticated
  USING (true);

-- Anyone can view war logs
CREATE POLICY "Anyone can view clan war logs"
  ON clan_war_log FOR SELECT
  TO authenticated
  USING (true);

-- Only system can insert/update wars (through functions)
CREATE POLICY "System can manage clan wars"
  ON clan_wars FOR ALL
  TO authenticated
  USING (false)
  WITH CHECK (false);

-- Only system can insert war logs
CREATE POLICY "System can insert war logs"
  ON clan_war_log FOR INSERT
  TO authenticated
  WITH CHECK (false);

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Check if clan can declare war
CREATE OR REPLACE FUNCTION can_clan_declare_war(p_clan_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan record;
  v_active_wars integer;
BEGIN
  -- Get clan info
  SELECT * INTO v_clan FROM clans WHERE id = p_clan_id;
  
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  
  -- Check clan level and member count
  IF v_clan.level < 2 THEN
    RETURN false;
  END IF;
  
  IF v_clan.member_count < 3 THEN
    RETURN false;
  END IF;
  
  -- Check if clan already has an active or pending war
  SELECT COUNT(*) INTO v_active_wars
  FROM clan_wars
  WHERE (attacker_clan_id = p_clan_id OR defender_clan_id = p_clan_id)
    AND status IN ('pending', 'active');
  
  RETURN v_active_wars = 0;
END;
$$;

-- Get active war for a clan
CREATE OR REPLACE FUNCTION get_clan_active_war(p_clan_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_war record;
  v_attacker_clan record;
  v_defender_clan record;
BEGIN
  SELECT * INTO v_war
  FROM clan_wars
  WHERE (attacker_clan_id = p_clan_id OR defender_clan_id = p_clan_id)
    AND status IN ('pending', 'active')
  ORDER BY created_at DESC
  LIMIT 1;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  SELECT * INTO v_attacker_clan FROM clans WHERE id = v_war.attacker_clan_id;
  SELECT * INTO v_defender_clan FROM clans WHERE id = v_war.defender_clan_id;
  
  RETURN jsonb_build_object(
    'id', v_war.id,
    'status', v_war.status,
    'attacker_clan', jsonb_build_object(
      'id', v_attacker_clan.id,
      'name', v_attacker_clan.name,
      'tag', v_attacker_clan.tag,
      'kills', v_war.attacker_kills,
      'score', v_war.attacker_score
    ),
    'defender_clan', jsonb_build_object(
      'id', v_defender_clan.id,
      'name', v_defender_clan.name,
      'tag', v_defender_clan.tag,
      'kills', v_war.defender_kills,
      'score', v_war.defender_score
    ),
    'declared_at', v_war.declared_at,
    'started_at', v_war.started_at,
    'war_message', v_war.war_declaration_message
  );
END;
$$;

-- Check if two players are in warring clans
CREATE OR REPLACE FUNCTION are_clans_at_war(p_player1_id uuid, p_player2_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan1_id uuid;
  v_clan2_id uuid;
  v_war_count integer;
BEGIN
  -- Get clan IDs
  SELECT clan_id INTO v_clan1_id FROM players WHERE id = p_player1_id;
  SELECT clan_id INTO v_clan2_id FROM players WHERE id = p_player2_id;
  
  IF v_clan1_id IS NULL OR v_clan2_id IS NULL THEN
    RETURN false;
  END IF;
  
  -- Check if their clans have an active war
  SELECT COUNT(*) INTO v_war_count
  FROM clan_wars
  WHERE status = 'active'
    AND (
      (attacker_clan_id = v_clan1_id AND defender_clan_id = v_clan2_id)
      OR
      (attacker_clan_id = v_clan2_id AND defender_clan_id = v_clan1_id)
    );
  
  RETURN v_war_count > 0;
END;
$$;
