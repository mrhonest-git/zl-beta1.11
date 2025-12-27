/*
  # Fix Power Leaderboard ID Column Name

  ## Changes
  - Updates get_power_leaderboard function to return 'id' instead of 'player_id'
  - This ensures consistency with regular player queries and makes the frontend code work correctly
  - No database structure changes, only function return type

  ## Impact
  - Fixes issue where clicking on power leaderboard players navigates to wrong profile
  - Maintains compatibility with existing RankedPlayer interface in frontend
*/

-- Drop and recreate the power leaderboard function with corrected column name
DROP FUNCTION IF EXISTS get_power_leaderboard(INTEGER);

CREATE OR REPLACE FUNCTION get_power_leaderboard(limit_count INTEGER DEFAULT 100)
RETURNS TABLE (
  id UUID,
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

GRANT EXECUTE ON FUNCTION get_power_leaderboard(INTEGER) TO authenticated;