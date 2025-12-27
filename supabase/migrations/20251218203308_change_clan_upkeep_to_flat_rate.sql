/*
  # Change Clan Upkeep to Flat 10 Gold/Day

  1. Changes
    - Update clan upkeep from "10 + (2 × member_count)" to flat 10 gold/day
    - Simplifies clan management and makes costs predictable
    - Updates check_clan_upkeep function

  2. Security
    - No security changes
*/

CREATE OR REPLACE FUNCTION check_clan_upkeep(p_clan_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_last_check timestamptz;
  v_now timestamptz := now();
  v_upkeep_cost integer := 10;  -- Changed to flat 10 gold/day
  v_clan_gold integer;
  v_member_count integer;
BEGIN
  SELECT last_upkeep_check, gold, member_count
  INTO v_last_check, v_clan_gold, v_member_count
  FROM clans
  WHERE id = p_clan_id;

  IF v_now - v_last_check >= interval '24 hours' THEN
    IF v_clan_gold >= v_upkeep_cost THEN
      UPDATE clans
      SET gold = gold - v_upkeep_cost,
          last_upkeep_check = v_now
      WHERE id = p_clan_id;
      
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (p_clan_id, 'upkeep', 
              format('Daily upkeep paid: %s gold', v_upkeep_cost));
    ELSE
      UPDATE clans
      SET bonuses_disabled_until = v_now + interval '24 hours',
          last_upkeep_check = v_now
      WHERE id = p_clan_id;
      
      INSERT INTO clan_logs (clan_id, log_type, message)
      VALUES (p_clan_id, 'upkeep_failed', 
              format('Upkeep failed! Required %s gold, had %s. Bonuses disabled for 24h.', 
                     v_upkeep_cost, v_clan_gold));
    END IF;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION check_clan_upkeep(uuid) TO authenticated;
