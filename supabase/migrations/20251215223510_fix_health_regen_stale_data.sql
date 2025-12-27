/*
  # Fix stale player data in apply_health_regen
  
  1. Problem
    - When health is already at max, apply_health_regen returns player data
      fetched at the start of the function
    - This data doesn't include turn regeneration updates from apply_turn_regen
    - Results in quest/pvp actions using stale turn counts
  
  2. Solution
    - Always re-fetch player data before returning
    - Ensures all recent updates are included in returned data
    
  3. Security
    - No security changes, just data consistency fix
*/

CREATE OR REPLACE FUNCTION apply_health_regen(player_uuid UUID)
RETURNS players
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  player_record players;
  elapsed_hours NUMERIC;
  base_health_to_add NUMERIC;
  health_to_add INTEGER;
  hours_passed INTEGER;
  new_health INTEGER;
  new_last_health_regen_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  -- If health is already maxed, re-fetch to get latest data (including turn regen)
  IF player_record.health >= player_record.max_health THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  elapsed_hours := EXTRACT(EPOCH FROM (NOW() - player_record.last_health_regen_at)) / 3600;
  
  hours_passed := FLOOR(elapsed_hours)::INTEGER;
  
  IF hours_passed <= 0 THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  -- Apply god modifier (Hermes gets +50% health regen)
  base_health_to_add := apply_god_modifiers(player_record.faction, 'health_regen', hours_passed::NUMERIC);
  health_to_add := FLOOR(LEAST(base_health_to_add, player_record.max_health - player_record.health))::INTEGER;
  
  IF health_to_add <= 0 THEN
    SELECT * INTO player_record FROM players WHERE id = player_uuid;
    RETURN player_record;
  END IF;
  
  new_health := LEAST(player_record.health + health_to_add, player_record.max_health);
  
  new_last_health_regen_at := player_record.last_health_regen_at + (hours_passed * INTERVAL '1 hour');
  
  UPDATE players
  SET 
    health = new_health,
    last_health_regen_at = new_last_health_regen_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$;

GRANT EXECUTE ON FUNCTION apply_health_regen(uuid) TO authenticated;
