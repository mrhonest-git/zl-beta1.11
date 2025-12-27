/*
  # Fix log_clan_reputation_change Parameter Type

  1. Changes
    - Update log_clan_reputation_change to accept json instead of jsonb for 4th parameter
    - This fixes compatibility issues when the function is called with json type
    - PostgreSQL is strict about json vs jsonb types

  2. Security
    - No security changes
*/

-- Drop the old function and recreate with json parameter
DROP FUNCTION IF EXISTS log_clan_reputation_change(uuid, integer, text, jsonb);

CREATE OR REPLACE FUNCTION log_clan_reputation_change(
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
    INSERT INTO clan_reputation_log (clan_id, delta, reason, details)
    VALUES (p_clan_id, p_delta, p_reason, p_details::jsonb);
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION log_clan_reputation_change(uuid, integer, text, json) TO authenticated;
