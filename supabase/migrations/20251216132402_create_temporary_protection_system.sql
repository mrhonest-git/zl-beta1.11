/*
  # Create Temporary New Player Protection System

  1. Overview
    - Protection is temporary and automatic for new players
    - Ends when EITHER condition fails: level >= 5 OR account_age >= 72 hours
    - Cannot be exploited by staying low level
    - All enforcement is server-side

  2. New Functions
    - `get_protection_status(player_user_id)`: Returns protection state for a player
      - is_protected (boolean)
      - protection_expires_at (timestamptz)
      - reason (text)
    - `check_and_log_protection_end(player_user_id)`: Logs when protection ends for first time

  3. Protection Rules
    - While Protected:
      - Cannot initiate PvP attacks
      - If attacked: losses reduced by 80%
      - Attacker gains reduced by 80%
    - No other gameplay penalties

  4. Action Log Integration
    - New action_type: 'protection_ended'
    - Logged once when player first loses protection

  5. Security
    - All logic enforced server-side
    - Dynamic calculation prevents exploitation
*/

-- Add 'protection_ended' to action_types constraint
ALTER TABLE action_logs DROP CONSTRAINT IF EXISTS action_logs_action_type_check;

ALTER TABLE action_logs ADD CONSTRAINT action_logs_action_type_check 
CHECK (action_type IN (
  'work',
  'gather',
  'train',
  'quest',
  'pvp_attack',
  'pvp_defend',
  'heal',
  'upkeep',
  'upgrade_halls',
  'upgrade_walls',
  'upgrade_barracks',
  'upgrade_temple',
  'upgrade_workshop',
  'upgrade_market',
  'protection_ended'
));

-- Function to get protection status for a player
CREATE OR REPLACE FUNCTION get_protection_status(player_user_id uuid)
RETURNS TABLE(
  is_protected boolean,
  protection_expires_at timestamptz,
  reason text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  player_level int;
  player_created_at timestamptz;
  account_age_hours numeric;
  protection_end_time timestamptz;
BEGIN
  -- Get player data
  SELECT level, created_at
  INTO player_level, player_created_at
  FROM players
  WHERE id = player_user_id;

  IF player_created_at IS NULL THEN
    -- Player not found
    RETURN QUERY SELECT false, NULL::timestamptz, 'Player not found'::text;
    RETURN;
  END IF;

  -- Calculate account age in hours
  account_age_hours := EXTRACT(EPOCH FROM (NOW() - player_created_at)) / 3600;
  protection_end_time := player_created_at + INTERVAL '72 hours';

  -- Protected if BOTH conditions are true: level < 5 AND account_age < 72 hours
  IF player_level < 5 AND account_age_hours < 72 THEN
    RETURN QUERY SELECT
      true,
      protection_end_time,
      'Under level 5 and within first 72 hours'::text;
  ELSE
    -- Not protected - determine why
    IF player_level >= 5 THEN
      RETURN QUERY SELECT
        false,
        protection_end_time,
        'Reached level 5'::text;
    ELSE
      RETURN QUERY SELECT
        false,
        protection_end_time,
        '72 hours elapsed'::text;
    END IF;
  END IF;
END;
$$;

-- Function to check and log protection end (called by other functions)
CREATE OR REPLACE FUNCTION check_and_log_protection_end(player_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  protection_status record;
  already_logged boolean;
BEGIN
  -- Get current protection status
  SELECT * INTO protection_status
  FROM get_protection_status(player_user_id);

  -- If no longer protected, check if we've already logged it
  IF NOT protection_status.is_protected THEN
    SELECT EXISTS(
      SELECT 1 FROM action_logs
      WHERE player_id = player_user_id
      AND action_type = 'protection_ended'
    ) INTO already_logged;

    -- Log protection end if not already logged
    IF NOT already_logged THEN
      INSERT INTO action_logs (player_id, action_type, result_text, success)
      VALUES (
        player_user_id,
        'protection_ended',
        'Your divine protection has faded.',
        true
      );
    END IF;
  END IF;
END;
$$;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION get_protection_status(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION check_and_log_protection_end(uuid) TO authenticated;