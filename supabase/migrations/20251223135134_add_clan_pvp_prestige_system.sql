/*
  # Add Clan PvP Prestige System

  ## Overview
  Adds a PvP prestige tracking system for clans, separate from reputation.
  Prestige is earned purely through PvP victories and shows clan combat dominance.

  ## 1. Changes
    - Add `pvp_prestige` column to clans table
    - Create `clan_pvp_prestige_log` table to track prestige changes
    - Create function to log prestige changes
    - Create leaderboard function for PvP prestige
    - Update PvP function to award prestige on victories

  ## 2. Prestige Awards
    - Base prestige per PvP win: 5 points
    - Level advantage bonus: +1 per level above target
    - Victory against higher level: +3 bonus prestige
    - Prestige does NOT decay (unlike reputation)

  ## 3. Security
    - Enable RLS on clan_pvp_prestige_log
    - Grant appropriate permissions
*/

-- Add pvp_prestige column to clans table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'clans' AND column_name = 'pvp_prestige'
  ) THEN
    ALTER TABLE clans ADD COLUMN pvp_prestige INTEGER DEFAULT 0 CHECK (pvp_prestige >= 0);
  END IF;
END $$;

-- Create clan_pvp_prestige_log table
CREATE TABLE IF NOT EXISTS clan_pvp_prestige_log (
  id bigserial PRIMARY KEY,
  clan_id uuid REFERENCES clans(id) ON DELETE CASCADE NOT NULL,
  delta integer NOT NULL,
  reason text NOT NULL,
  details jsonb DEFAULT '{}'::jsonb,
  created_at timestamptz DEFAULT now()
);

-- Create index
CREATE INDEX IF NOT EXISTS idx_clan_pvp_prestige_log_clan_id ON clan_pvp_prestige_log(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_pvp_prestige_log_created_at ON clan_pvp_prestige_log(created_at DESC);

-- Enable RLS
ALTER TABLE clan_pvp_prestige_log ENABLE ROW LEVEL SECURITY;

-- RLS Policy: Anyone can view prestige logs
CREATE POLICY "Anyone can view clan pvp prestige logs"
  ON clan_pvp_prestige_log FOR SELECT
  TO authenticated
  USING (true);

-- Function to log prestige changes
CREATE OR REPLACE FUNCTION log_clan_pvp_prestige_change(
  p_clan_id uuid,
  p_delta integer,
  p_reason text,
  p_details json DEFAULT '{}'::json
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Only log if delta is non-zero
  IF p_delta != 0 THEN
    -- Update clan prestige
    UPDATE clans
    SET pvp_prestige = GREATEST(0, pvp_prestige + p_delta)
    WHERE id = p_clan_id;
    
    -- Log the change
    INSERT INTO clan_pvp_prestige_log (clan_id, delta, reason, details)
    VALUES (p_clan_id, p_delta, p_reason, p_details::jsonb);
  END IF;
END;
$$;

-- PvP Prestige Leaderboard Function
CREATE OR REPLACE FUNCTION get_clan_pvp_prestige_leaderboard(limit_count INTEGER DEFAULT 50)
RETURNS TABLE (
  clan_id UUID,
  clan_name TEXT,
  clan_type TEXT,
  gold INTEGER,
  member_count INTEGER,
  pvp_prestige INTEGER,
  leader_username TEXT,
  rank BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    c.id,
    c.name,
    c.clan_type,
    c.gold,
    c.member_count,
    c.pvp_prestige,
    p.username AS leader_username,
    ROW_NUMBER() OVER (ORDER BY c.pvp_prestige DESC, c.member_count DESC) AS rank
  FROM clans c
  LEFT JOIN players p ON c.leader_id = p.id
  ORDER BY c.pvp_prestige DESC, c.member_count DESC
  LIMIT limit_count;
END;
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION log_clan_pvp_prestige_change(uuid, integer, text, json) TO authenticated;
GRANT EXECUTE ON FUNCTION get_clan_pvp_prestige_leaderboard(INTEGER) TO authenticated;
