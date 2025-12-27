/*
  # Sort online players by donor tier

  1. Changes
    - Update get_online_players function to sort by donor tier first (highest to lowest)
    - Donors appear at the top in order: PURPLE > RED > ORANGE > GREEN
    - Non-donors appear below donors
    - Within each tier group, sort by last activity

  2. Sorting Order
    - PURPLE tier (5) - $100+ donors
    - RED tier (4) - $50+ donors
    - ORANGE tier (3) - $25+ donors
    - GREEN tier (2) - $5+ donors
    - NONE tier (1) - Non-donors
*/

CREATE OR REPLACE FUNCTION get_online_players()
RETURNS TABLE (
  player_id uuid,
  username text,
  faction text,
  clan_name text,
  donor_tier text,
  last_activity timestamptz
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
    c.name as clan_name,
    COALESCE(p.donor_tier, 'NONE') as donor_tier,
    pr.last_activity
  FROM players p
  LEFT JOIN clan_members cm ON cm.player_id = p.id
  LEFT JOIN clans c ON c.id = cm.clan_id
  LEFT JOIN player_presence pr ON pr.player_id = p.id
  WHERE pr.last_activity > NOW() - INTERVAL '10 minutes'
  ORDER BY
    -- Sort by donor tier (highest first)
    CASE COALESCE(p.donor_tier, 'NONE')
      WHEN 'PURPLE' THEN 5
      WHEN 'RED' THEN 4
      WHEN 'ORANGE' THEN 3
      WHEN 'GREEN' THEN 2
      ELSE 1
    END DESC,
    -- Then by activity within each tier
    pr.last_activity DESC;
END;
$$;