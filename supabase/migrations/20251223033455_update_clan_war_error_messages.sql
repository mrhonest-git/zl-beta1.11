/*
  # Update Clan War Error Messages

  1. Changes
    - Update error messages in clan_declare_war to remove level 2 requirement
    - Only mention member count and active war requirements
*/

CREATE OR REPLACE FUNCTION clan_declare_war(
  p_player_id uuid,
  p_target_clan_id uuid,
  p_message text DEFAULT 'We declare war!'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_attacker_clan_id uuid;
  v_attacker_clan record;
  v_defender_clan record;
  v_war_id uuid;
  v_can_declare boolean;
BEGIN
  -- Get player
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;
  
  -- Get player's clan_id from clan_members
  SELECT clan_id INTO v_attacker_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;
  
  IF v_attacker_clan_id IS NULL THEN
    RAISE EXCEPTION 'You must be in a clan to declare war';
  END IF;
  
  -- Get attacker clan
  SELECT * INTO v_attacker_clan FROM clans WHERE id = v_attacker_clan_id FOR UPDATE;
  
  -- Check if player is leader
  IF v_attacker_clan.leader_id != p_player_id THEN
    RAISE EXCEPTION 'Only the clan leader can declare war';
  END IF;
  
  -- Get defender clan
  SELECT * INTO v_defender_clan FROM clans WHERE id = p_target_clan_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target clan not found';
  END IF;
  
  -- Can't declare war on own clan
  IF v_attacker_clan.id = v_defender_clan.id THEN
    RAISE EXCEPTION 'You cannot declare war on your own clan';
  END IF;
  
  -- Check if attacker can declare war
  v_can_declare := can_clan_declare_war(v_attacker_clan.id);
  IF NOT v_can_declare THEN
    RAISE EXCEPTION 'Your clan cannot declare war right now (need 3+ members and no active wars)';
  END IF;
  
  -- Check if defender can be declared on
  v_can_declare := can_clan_declare_war(v_defender_clan.id);
  IF NOT v_can_declare THEN
    RAISE EXCEPTION 'Target clan cannot be declared war upon right now (need 3+ members and no active wars)';
  END IF;
  
  -- Check gold cost
  IF v_attacker_clan.gold < 1000 THEN
    RAISE EXCEPTION 'Your clan needs 1000 gold to declare war (current: %)', v_attacker_clan.gold;
  END IF;
  
  -- Deduct gold
  UPDATE clans
  SET gold = gold - 1000
  WHERE id = v_attacker_clan.id;
  
  -- Create war
  INSERT INTO clan_wars (
    attacker_clan_id,
    defender_clan_id,
    declared_by,
    war_declaration_message,
    status
  )
  VALUES (
    v_attacker_clan.id,
    v_defender_clan.id,
    p_player_id,
    p_message,
    'pending'
  )
  RETURNING id INTO v_war_id;
  
  -- Log to world events
  INSERT INTO world_events (event_type, public_text, related_clan_id)
  VALUES (
    'clan_war_declared',
    format('🗡️ [%s] has declared war on [%s]! "%s"',
      v_attacker_clan.name,
      v_defender_clan.name,
      p_message
    ),
    v_attacker_clan.id
  );
  
  RETURN jsonb_build_object(
    'success', true,
    'message', format('War declared against [%s]! They have 24 hours to respond.', v_defender_clan.name),
    'war_id', v_war_id,
    'gold_spent', 1000
  );
END;
$$;