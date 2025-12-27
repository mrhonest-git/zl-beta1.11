/*
  # Clan System Implementation

  ## Overview
  Complete clan system for early-2000s browser RPG with social coordination,
  visibility, and light strategic bonuses.

  ## 1. New Tables
    
  ### `clans`
    - `id` (uuid, primary key)
    - `name` (text, unique) - Clan name
    - `description` (text) - Clan description
    - `motd` (text) - Message of the day, editable by leader
    - `leader_id` (uuid, references players) - Clan leader
    - `clan_type` (text) - WAR, DEFENSE, or PROSPERITY
    - `gold` (integer) - Clan treasury
    - `member_count` (integer) - Current member count
    - `last_upkeep_check` (timestamptz) - Last time upkeep was checked
    - `bonuses_disabled_until` (timestamptz, nullable) - When bonuses re-enable
    - `last_rally_at` (timestamptz, nullable) - Last time rally was used
    - `created_at` (timestamptz)
    
  ### `clan_members`
    - `id` (uuid, primary key)
    - `clan_id` (uuid, references clans)
    - `player_id` (uuid, references players, unique)
    - `role` (text) - Leader, Officer, Member
    - `joined_at` (timestamptz)
    - `can_rejoin_at` (timestamptz, nullable) - 24h cooldown after leaving
    
  ### `clan_logs`
    - `id` (bigserial, primary key)
    - `clan_id` (uuid, references clans)
    - `log_type` (text) - join, leave, kick, rally, upkeep_failed, pvp_attack, etc.
    - `message` (text) - Log message
    - `created_at` (timestamptz)
    
  ### `clan_invites`
    - `id` (uuid, primary key)
    - `clan_id` (uuid, references clans)
    - `player_id` (uuid, references players)
    - `invited_by` (uuid, references players)
    - `created_at` (timestamptz)
    - Unique constraint on (clan_id, player_id)

  ## 2. Clan Types and Bonuses
    - WAR: +5% PvP gains, +5% PvP losses
    - DEFENSE: -8% losses taken
    - PROSPERITY: +5% gold income from Work/Quest

  ## 3. Rules
    - Level 10+ to create clan
    - 250 gold creation cost
    - Soft cap: 15 members, Hard cap: 20 members
    - Daily upkeep: 10 + (2 × member_count) gold
    - 24-hour cooldown after leaving/being kicked
    - Rally: +1 turn to all members, once per 24h

  ## 4. Security
    - Enable RLS on all clan tables
    - Players can view clans
    - Only clan officers can mutate clan state via RPCs
*/

-- Create clans table
CREATE TABLE IF NOT EXISTS clans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text UNIQUE NOT NULL,
  description text DEFAULT '',
  motd text DEFAULT '',
  leader_id uuid REFERENCES players(id) ON DELETE CASCADE NOT NULL,
  clan_type text NOT NULL CHECK (clan_type IN ('WAR', 'DEFENSE', 'PROSPERITY')),
  gold integer DEFAULT 0 CHECK (gold >= 0),
  member_count integer DEFAULT 1 CHECK (member_count >= 0),
  last_upkeep_check timestamptz DEFAULT now(),
  bonuses_disabled_until timestamptz,
  last_rally_at timestamptz,
  created_at timestamptz DEFAULT now()
);

-- Create clan_members table
CREATE TABLE IF NOT EXISTS clan_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  clan_id uuid REFERENCES clans(id) ON DELETE CASCADE NOT NULL,
  player_id uuid REFERENCES players(id) ON DELETE CASCADE NOT NULL UNIQUE,
  role text DEFAULT 'Member' CHECK (role IN ('Leader', 'Officer', 'Member')),
  joined_at timestamptz DEFAULT now(),
  can_rejoin_at timestamptz
);

-- Create clan_logs table
CREATE TABLE IF NOT EXISTS clan_logs (
  id bigserial PRIMARY KEY,
  clan_id uuid REFERENCES clans(id) ON DELETE CASCADE NOT NULL,
  log_type text NOT NULL,
  message text NOT NULL,
  created_at timestamptz DEFAULT now()
);

-- Create clan_invites table
CREATE TABLE IF NOT EXISTS clan_invites (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  clan_id uuid REFERENCES clans(id) ON DELETE CASCADE NOT NULL,
  player_id uuid REFERENCES players(id) ON DELETE CASCADE NOT NULL,
  invited_by uuid REFERENCES players(id) ON DELETE CASCADE NOT NULL,
  created_at timestamptz DEFAULT now(),
  UNIQUE(clan_id, player_id)
);

-- Create indexes
CREATE INDEX IF NOT EXISTS idx_clan_members_clan_id ON clan_members(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_members_player_id ON clan_members(player_id);
CREATE INDEX IF NOT EXISTS idx_clan_logs_clan_id ON clan_logs(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_logs_created_at ON clan_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_clan_invites_player_id ON clan_invites(player_id);
CREATE INDEX IF NOT EXISTS idx_clan_invites_clan_id ON clan_invites(clan_id);

-- Enable RLS
ALTER TABLE clans ENABLE ROW LEVEL SECURITY;
ALTER TABLE clan_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE clan_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE clan_invites ENABLE ROW LEVEL SECURITY;

-- RLS Policies for clans (all authenticated users can view clans)
CREATE POLICY "Anyone can view clans"
  ON clans FOR SELECT
  TO authenticated
  USING (true);

-- RLS Policies for clan_members
CREATE POLICY "Anyone can view clan members"
  ON clan_members FOR SELECT
  TO authenticated
  USING (true);

-- RLS Policies for clan_logs
CREATE POLICY "Clan members can view their clan logs"
  ON clan_logs FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = clan_logs.clan_id
      AND clan_members.player_id = auth.uid()
    )
  );

-- RLS Policies for clan_invites
CREATE POLICY "Players can view their own invites"
  ON clan_invites FOR SELECT
  TO authenticated
  USING (player_id = auth.uid());

-- Helper function: Check and apply daily upkeep
CREATE OR REPLACE FUNCTION check_clan_upkeep(p_clan_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_last_check timestamptz;
  v_now timestamptz := now();
  v_upkeep_cost integer;
  v_clan_gold integer;
  v_member_count integer;
BEGIN
  -- Get clan data
  SELECT last_upkeep_check, gold, member_count
  INTO v_last_check, v_clan_gold, v_member_count
  FROM clans
  WHERE id = p_clan_id;

  -- Check if upkeep is due (more than 24 hours since last check)
  IF v_now - v_last_check >= interval '24 hours' THEN
    v_upkeep_cost := 10 + (2 * v_member_count);
    
    IF v_clan_gold >= v_upkeep_cost THEN
      -- Deduct upkeep
      UPDATE clans
      SET gold = gold - v_upkeep_cost,
          last_upkeep_check = v_now
      WHERE id = p_clan_id;
      
      -- Log successful upkeep
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (p_clan_id, 'upkeep', 
              format('Daily upkeep paid: %s gold', v_upkeep_cost));
    ELSE
      -- Disable bonuses for 24 hours
      UPDATE clans
      SET bonuses_disabled_until = v_now + interval '24 hours',
          last_upkeep_check = v_now
      WHERE id = p_clan_id;
      
      -- Log failed upkeep
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (p_clan_id, 'upkeep_failed', 
              format('Upkeep failed! Required %s gold, had %s. Bonuses disabled for 24h.', 
                     v_upkeep_cost, v_clan_gold));
    END IF;
  END IF;
END;
$$;

-- Helper function: Get clan bonuses for a player
CREATE OR REPLACE FUNCTION get_clan_bonuses(p_player_id uuid)
RETURNS TABLE(
  clan_type text,
  bonuses_active boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    c.clan_type,
    (c.bonuses_disabled_until IS NULL OR c.bonuses_disabled_until < now()) as bonuses_active
  FROM clans c
  INNER JOIN clan_members cm ON cm.clan_id = c.id
  WHERE cm.player_id = p_player_id;
END;
$$;