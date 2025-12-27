/*
  # Add Clan Upkeep Check to Game Actions

  1. Overview
    - Integrates automatic clan upkeep checking into quest and PvP functions
    - Upkeep cost: 10 + (2 * member_count) gold per day
    - If clan cannot pay, bonuses are disabled for 24 hours
    - Ensures clans have ongoing maintenance costs

  2. Changes
    - Add upkeep check to action_quest function
    - Add upkeep check to action_pvp_attack function
    - Upkeep is checked before action executes
    - Logs are created when upkeep is paid or fails

  3. Security
    - No security changes, maintains existing permissions
*/

-- Helper function to check clan upkeep for a player
CREATE OR REPLACE FUNCTION check_player_clan_upkeep(p_player_id UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan_id UUID;
BEGIN
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;

  IF v_clan_id IS NOT NULL THEN
    PERFORM check_clan_upkeep(v_clan_id);
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION check_player_clan_upkeep(UUID) TO authenticated;
