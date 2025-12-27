/*
  # Fix can_clan_declare_war Function - Remove Level Check

  1. Changes
    - Remove the level check from can_clan_declare_war function
    - Clans table doesn't have a level column
    - Only require 3+ members and no active wars to declare war

  2. Business Rules Updated
    - Clans need 3+ members to declare war
    - Cannot have any active or pending wars
*/

CREATE OR REPLACE FUNCTION can_clan_declare_war(p_clan_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_clan record;
  v_active_wars integer;
BEGIN
  -- Get clan info
  SELECT * INTO v_clan FROM clans WHERE id = p_clan_id;
  
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  
  -- Check member count
  IF v_clan.member_count < 3 THEN
    RETURN false;
  END IF;
  
  -- Check if clan already has an active or pending war
  SELECT COUNT(*) INTO v_active_wars
  FROM clan_wars
  WHERE (attacker_clan_id = p_clan_id OR defender_clan_id = p_clan_id)
    AND status IN ('pending', 'active');
  
  RETURN v_active_wars = 0;
END;
$$;