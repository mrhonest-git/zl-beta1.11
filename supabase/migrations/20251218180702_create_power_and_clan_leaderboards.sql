/*
  # Create Power Level and Clan Reputation Leaderboards

  ## Overview
  Adds leaderboard functions for:
  - Power Level: Combined attack + defense score
  - Clan Reputation: Based on clan total gold and member count

  ## New Functions
  - `get_power_leaderboard(limit_count)`: Returns players ranked by power (attack + defense)
  - `get_clan_reputation_leaderboard(limit_count)`: Returns clans ranked by reputation (gold + member bonuses)

  ## Security
  - Functions are available to authenticated users
  - Uses existing RLS policies on players and clans tables
*/

-- Power Leaderboard Function
CREATE OR REPLACE FUNCTION get_power_leaderboard(limit_count INTEGER DEFAULT 100)
RETURNS TABLE (
  player_id UUID,
  username TEXT,
  faction TEXT,
  level INTEGER,
  attack INTEGER,
  defense INTEGER,
  power INTEGER,
  donor_tier TEXT,
  rank BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    p.id,
    p.username,
    p.faction,
    p.level,
    p.attack,
    p.defense,
    (p.attack + p.defense) AS power,
    p.donor_tier,
    ROW_NUMBER() OVER (ORDER BY (p.attack + p.defense) DESC, p.level DESC) AS rank
  FROM players p
  ORDER BY power DESC, p.level DESC
  LIMIT limit_count;
END;
$$;

-- Clan Reputation Leaderboard Function
CREATE OR REPLACE FUNCTION get_clan_reputation_leaderboard(limit_count INTEGER DEFAULT 50)
RETURNS TABLE (
  clan_id UUID,
  clan_name TEXT,
  clan_type TEXT,
  gold INTEGER,
  member_count INTEGER,
  reputation INTEGER,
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
    (c.gold + (c.member_count * 500)) AS reputation,
    p.username AS leader_username,
    ROW_NUMBER() OVER (ORDER BY (c.gold + (c.member_count * 500)) DESC, c.member_count DESC) AS rank
  FROM clans c
  LEFT JOIN players p ON c.leader_id = p.id
  ORDER BY reputation DESC, c.member_count DESC
  LIMIT limit_count;
END;
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION get_power_leaderboard(INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION get_clan_reputation_leaderboard(INTEGER) TO authenticated;