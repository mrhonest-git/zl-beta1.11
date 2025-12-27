/*
  # PvP Fame and Influence System

  1. Overview
    - Adds fame/reputation tracking for notable PvP achievements
    - Higher-level players gain more fame and recognition from victories
    - Creates a system where level determines the scale of PvP impact

  2. New Columns for Players Table
    - `fame` (integer): Reputation score from PvP victories
    - `total_pvp_wins` (integer): Career victory count
    - `total_pvp_losses` (integer): Career loss count
    - `legendary_victories` (integer): Wins against higher-level opponents
    - `most_valuable_victory` (jsonb): Details of best win

  3. New Tables
    - `pvp_fame_log`: Tracks fame gains/losses with context
    - `clan_pvp_contributions`: Tracks how PvP affects clan standing

  4. Features
    - Fame gain scales with attacker level and target level
    - High-level battles generate more fame
    - Clan members contribute to clan reputation through victories
    - Notable victories are tracked and celebrated
*/

-- Add fame and influence columns to players table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'fame'
  ) THEN
    ALTER TABLE players ADD COLUMN fame INTEGER DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'total_pvp_wins'
  ) THEN
    ALTER TABLE players ADD COLUMN total_pvp_wins INTEGER DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'total_pvp_losses'
  ) THEN
    ALTER TABLE players ADD COLUMN total_pvp_losses INTEGER DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'legendary_victories'
  ) THEN
    ALTER TABLE players ADD COLUMN legendary_victories INTEGER DEFAULT 0;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'players' AND column_name = 'most_valuable_victory'
  ) THEN
    ALTER TABLE players ADD COLUMN most_valuable_victory JSONB DEFAULT NULL;
  END IF;
END $$;

-- Create fame log table
CREATE TABLE IF NOT EXISTS pvp_fame_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  player_id UUID NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  fame_delta INTEGER NOT NULL,
  reason TEXT NOT NULL,
  context JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_pvp_fame_log_player_id ON pvp_fame_log(player_id);
CREATE INDEX IF NOT EXISTS idx_pvp_fame_log_created_at ON pvp_fame_log(created_at DESC);

-- Create clan PvP contributions table
CREATE TABLE IF NOT EXISTS clan_pvp_contributions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  clan_id UUID NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  player_id UUID NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  contribution_type TEXT NOT NULL CHECK (contribution_type IN ('victory', 'defense', 'legendary_win')),
  fame_earned INTEGER NOT NULL,
  gold_secured INTEGER DEFAULT 0,
  details JSONB DEFAULT '{}',
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_clan_pvp_contributions_clan_id ON clan_pvp_contributions(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_pvp_contributions_player_id ON clan_pvp_contributions(player_id);
CREATE INDEX IF NOT EXISTS idx_clan_pvp_contributions_created_at ON clan_pvp_contributions(created_at DESC);

-- Enable RLS
ALTER TABLE pvp_fame_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE clan_pvp_contributions ENABLE ROW LEVEL SECURITY;

-- RLS Policies for pvp_fame_log
CREATE POLICY "Users can view own fame log"
  ON pvp_fame_log FOR SELECT
  TO authenticated
  USING (player_id = auth.uid());

CREATE POLICY "Users can view all fame logs for leaderboard"
  ON pvp_fame_log FOR SELECT
  TO authenticated
  USING (true);

-- RLS Policies for clan_pvp_contributions
CREATE POLICY "Clan members can view clan contributions"
  ON clan_pvp_contributions FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM clan_members
      WHERE clan_members.clan_id = clan_pvp_contributions.clan_id
      AND clan_members.player_id = auth.uid()
    )
  );

-- Grant permissions
GRANT SELECT ON pvp_fame_log TO authenticated;
GRANT SELECT ON clan_pvp_contributions TO authenticated;
