/*
  # Fame and PvP Statistics Functions

  1. Overview
    - Provides RPC functions to query fame rankings and PvP statistics
    - Enables players to see their standing and achievements
    - Shows clan PvP contributions

  2. Functions Created
    - `get_fame_leaderboard`: Top players by fame
    - `get_pvp_statistics`: Player's PvP record and achievements
    - `get_clan_pvp_contributions`: Clan's PvP impact
    - `get_player_fame_history`: Individual fame gain/loss history

  3. Features
    - Fame-based rankings separate from level rankings
    - Track win/loss ratios and legendary victories
    - Show clan PvP impact and contributions
*/

-- Get fame leaderboard
CREATE OR REPLACE FUNCTION get_fame_leaderboard(p_limit INTEGER DEFAULT 50)
RETURNS TABLE (
  rank BIGINT,
  player_id UUID,
  username TEXT,
  level INTEGER,
  fame INTEGER,
  total_pvp_wins INTEGER,
  total_pvp_losses INTEGER,
  legendary_victories INTEGER,
  win_rate NUMERIC,
  most_valuable_victory JSONB
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    ROW_NUMBER() OVER (ORDER BY p.fame DESC, p.total_pvp_wins DESC) as rank,
    p.id as player_id,
    p.username,
    p.level,
    p.fame,
    p.total_pvp_wins,
    p.total_pvp_losses,
    p.legendary_victories,
    CASE
      WHEN (p.total_pvp_wins + p.total_pvp_losses) > 0
      THEN ROUND((p.total_pvp_wins::NUMERIC / (p.total_pvp_wins + p.total_pvp_losses)) * 100, 1)
      ELSE 0
    END as win_rate,
    p.most_valuable_victory
  FROM players p
  WHERE p.fame > 0
  ORDER BY p.fame DESC, p.total_pvp_wins DESC
  LIMIT p_limit;
END;
$$;

-- Get player's PvP statistics
CREATE OR REPLACE FUNCTION get_pvp_statistics(p_player_id UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_rank BIGINT;
  v_recent_battles JSONB;
  v_fame_trend INTEGER;
BEGIN
  -- Get player data
  SELECT * INTO v_player FROM players WHERE id = p_player_id;

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Get fame rank
  SELECT rank INTO v_rank
  FROM get_fame_leaderboard(999999)
  WHERE player_id = p_player_id;

  -- Get recent battle history
  SELECT json_agg(row_to_json(b))
  INTO v_recent_battles
  FROM (
    SELECT
      bl.created_at,
      bl.attacker_username,
      bl.defender_username,
      bl.winner_id,
      bl.attacker_power,
      bl.defender_power,
      bl.gold_stolen,
      bl.battle_text,
      CASE
        WHEN bl.winner_id = p_player_id THEN 'victory'
        WHEN bl.attacker_id = p_player_id OR bl.defender_id = p_player_id THEN 'defeat'
        ELSE 'unknown'
      END as outcome
    FROM battle_logs bl
    WHERE bl.attacker_id = p_player_id OR bl.defender_id = p_player_id
    ORDER BY bl.created_at DESC
    LIMIT 10
  ) b;

  -- Get fame trend (last 7 days)
  SELECT COALESCE(SUM(fame_delta), 0)
  INTO v_fame_trend
  FROM pvp_fame_log
  WHERE player_id = p_player_id
  AND created_at > NOW() - INTERVAL '7 days';

  RETURN json_build_object(
    'player', json_build_object(
      'username', v_player.username,
      'level', v_player.level,
      'fame', v_player.fame,
      'fame_rank', v_rank
    ),
    'record', json_build_object(
      'wins', v_player.total_pvp_wins,
      'losses', v_player.total_pvp_losses,
      'legendary_victories', v_player.legendary_victories,
      'win_rate', CASE
        WHEN (v_player.total_pvp_wins + v_player.total_pvp_losses) > 0
        THEN ROUND((v_player.total_pvp_wins::NUMERIC / (v_player.total_pvp_wins + v_player.total_pvp_losses)) * 100, 1)
        ELSE 0
      END
    ),
    'achievements', json_build_object(
      'most_valuable_victory', v_player.most_valuable_victory,
      'fame_trend_7d', v_fame_trend
    ),
    'recent_battles', COALESCE(v_recent_battles, '[]'::jsonb)
  );
END;
$$;

-- Get clan PvP contributions
CREATE OR REPLACE FUNCTION get_clan_pvp_contributions(p_clan_id UUID, p_days INTEGER DEFAULT 7)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_fame INTEGER;
  v_total_gold INTEGER;
  v_total_victories INTEGER;
  v_total_legendary INTEGER;
  v_top_contributors JSONB;
  v_recent_contributions JSONB;
BEGIN
  -- Calculate totals
  SELECT
    COALESCE(SUM(fame_earned), 0),
    COALESCE(SUM(gold_secured), 0),
    COALESCE(COUNT(*) FILTER (WHERE contribution_type IN ('victory', 'legendary_win')), 0),
    COALESCE(COUNT(*) FILTER (WHERE contribution_type = 'legendary_win'), 0)
  INTO v_total_fame, v_total_gold, v_total_victories, v_total_legendary
  FROM clan_pvp_contributions
  WHERE clan_id = p_clan_id
  AND created_at > NOW() - (p_days || ' days')::INTERVAL;

  -- Get top contributors
  SELECT json_agg(row_to_json(c))
  INTO v_top_contributors
  FROM (
    SELECT
      p.username,
      p.level,
      SUM(cpc.fame_earned) as fame_contributed,
      SUM(cpc.gold_secured) as gold_contributed,
      COUNT(*) FILTER (WHERE cpc.contribution_type IN ('victory', 'legendary_win')) as victories,
      COUNT(*) FILTER (WHERE cpc.contribution_type = 'legendary_win') as legendary_wins
    FROM clan_pvp_contributions cpc
    JOIN players p ON p.id = cpc.player_id
    WHERE cpc.clan_id = p_clan_id
    AND cpc.created_at > NOW() - (p_days || ' days')::INTERVAL
    GROUP BY p.id, p.username, p.level
    ORDER BY fame_contributed DESC
    LIMIT 10
  ) c;

  -- Get recent contributions
  SELECT json_agg(row_to_json(r))
  INTO v_recent_contributions
  FROM (
    SELECT
      p.username,
      cpc.contribution_type,
      cpc.fame_earned,
      cpc.gold_secured,
      cpc.details,
      cpc.created_at
    FROM clan_pvp_contributions cpc
    JOIN players p ON p.id = cpc.player_id
    WHERE cpc.clan_id = p_clan_id
    ORDER BY cpc.created_at DESC
    LIMIT 20
  ) r;

  RETURN json_build_object(
    'period_days', p_days,
    'totals', json_build_object(
      'fame', v_total_fame,
      'gold', v_total_gold,
      'victories', v_total_victories,
      'legendary_victories', v_total_legendary
    ),
    'top_contributors', COALESCE(v_top_contributors, '[]'::jsonb),
    'recent_contributions', COALESCE(v_recent_contributions, '[]'::jsonb)
  );
END;
$$;

-- Get player's fame history
CREATE OR REPLACE FUNCTION get_player_fame_history(p_player_id UUID, p_limit INTEGER DEFAULT 50)
RETURNS TABLE (
  id UUID,
  fame_delta INTEGER,
  reason TEXT,
  context JSONB,
  created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT
    pfl.id,
    pfl.fame_delta,
    pfl.reason,
    pfl.context,
    pfl.created_at
  FROM pvp_fame_log pfl
  WHERE pfl.player_id = p_player_id
  ORDER BY pfl.created_at DESC
  LIMIT p_limit;
END;
$$;

-- Grant permissions
GRANT EXECUTE ON FUNCTION get_fame_leaderboard(INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION get_pvp_statistics(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION get_clan_pvp_contributions(UUID, INTEGER) TO authenticated;
GRANT EXECUTE ON FUNCTION get_player_fame_history(UUID, INTEGER) TO authenticated;
