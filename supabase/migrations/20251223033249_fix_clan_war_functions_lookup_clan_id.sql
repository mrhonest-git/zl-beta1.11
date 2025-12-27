/*
  # Fix Clan War Functions to Look Up Clan ID

  1. Changes
    - Update all clan war functions to look up clan_id from clan_members table
    - Players table doesn't have clan_id column, it's in clan_members
    - Fix clan_declare_war, clan_respond_to_war, and clan_surrender_war

  2. Functions Updated
    - clan_declare_war
    - clan_respond_to_war
    - clan_surrender_war
*/

-- ============================================================================
-- DECLARE WAR
-- ============================================================================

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
    RAISE EXCEPTION 'Your clan cannot declare war right now (need level 2+, 3+ members, and no active wars)';
  END IF;
  
  -- Check if defender can be declared on
  v_can_declare := can_clan_declare_war(v_defender_clan.id);
  IF NOT v_can_declare THEN
    RAISE EXCEPTION 'Target clan cannot be declared war upon right now (need level 2+, 3+ members, and no active wars)';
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

-- ============================================================================
-- RESPOND TO WAR
-- ============================================================================

CREATE OR REPLACE FUNCTION clan_respond_to_war(
  p_player_id uuid,
  p_war_id uuid,
  p_accept boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_player_clan_id uuid;
  v_clan record;
  v_war record;
  v_attacker_clan record;
BEGIN
  -- Get player
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;
  
  -- Get player's clan_id from clan_members
  SELECT clan_id INTO v_player_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;
  
  IF v_player_clan_id IS NULL THEN
    RAISE EXCEPTION 'You must be in a clan';
  END IF;
  
  -- Get clan
  SELECT * INTO v_clan FROM clans WHERE id = v_player_clan_id FOR UPDATE;
  
  -- Check if player is leader
  IF v_clan.leader_id != p_player_id THEN
    RAISE EXCEPTION 'Only the clan leader can respond to war declarations';
  END IF;
  
  -- Get war
  SELECT * INTO v_war FROM clan_wars WHERE id = p_war_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'War not found';
  END IF;
  
  -- Check if clan is the defender
  IF v_war.defender_clan_id != v_clan.id THEN
    RAISE EXCEPTION 'Only the defending clan can respond to this war';
  END IF;
  
  -- Check if war is still pending
  IF v_war.status != 'pending' THEN
    RAISE EXCEPTION 'This war has already been responded to';
  END IF;
  
  -- Check if 24 hours have passed
  IF now() - v_war.declared_at > INTERVAL '24 hours' THEN
    -- Auto-decline
    UPDATE clan_wars
    SET status = 'ended',
        ended_at = now(),
        end_reason = 'timeout'
    WHERE id = p_war_id;
    
    RAISE EXCEPTION 'War declaration has expired (24 hour limit)';
  END IF;
  
  -- Get attacker clan
  SELECT * INTO v_attacker_clan FROM clans WHERE id = v_war.attacker_clan_id;
  
  IF p_accept THEN
    -- Accept war - start it
    UPDATE clan_wars
    SET status = 'active',
        started_at = now()
    WHERE id = p_war_id;
    
    -- Log to world events
    INSERT INTO world_events (event_type, public_text, related_clan_id)
    VALUES (
      'clan_war_started',
      format('⚔️ War has begun between [%s] and [%s]! The conflict will last 7 days.',
        v_attacker_clan.name,
        v_clan.name
      ),
      v_clan.id
    );
    
    RETURN jsonb_build_object(
      'success', true,
      'message', format('War accepted! Your clan is now at war with [%s] for 7 days.', v_attacker_clan.name),
      'status', 'active'
    );
  ELSE
    -- Decline war
    UPDATE clan_wars
    SET status = 'ended',
        ended_at = now(),
        end_reason = 'cancelled'
    WHERE id = p_war_id;
    
    -- Refund half the gold to attacker
    UPDATE clans
    SET gold = gold + 500
    WHERE id = v_war.attacker_clan_id;
    
    -- Log to world events
    INSERT INTO world_events (event_type, public_text, related_clan_id)
    VALUES (
      'clan_war_declined',
      format('[%s] has declined the war declaration from [%s].', v_clan.name, v_attacker_clan.name),
      v_clan.id
    );
    
    RETURN jsonb_build_object(
      'success', true,
      'message', 'War declined. The attacking clan receives a partial refund.',
      'status', 'ended'
    );
  END IF;
END;
$$;

-- ============================================================================
-- SURRENDER WAR
-- ============================================================================

CREATE OR REPLACE FUNCTION clan_surrender_war(p_player_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player record;
  v_player_clan_id uuid;
  v_clan record;
  v_war record;
  v_winner_clan_id uuid;
  v_winner_clan record;
  v_gold_stolen integer;
BEGIN
  -- Get player
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;
  
  -- Get player's clan_id from clan_members
  SELECT clan_id INTO v_player_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;
  
  IF v_player_clan_id IS NULL THEN
    RAISE EXCEPTION 'You must be in a clan';
  END IF;
  
  -- Get clan
  SELECT * INTO v_clan FROM clans WHERE id = v_player_clan_id FOR UPDATE;
  
  -- Check if player is leader
  IF v_clan.leader_id != p_player_id THEN
    RAISE EXCEPTION 'Only the clan leader can surrender';
  END IF;
  
  -- Get active war
  SELECT * INTO v_war
  FROM clan_wars
  WHERE (attacker_clan_id = v_clan.id OR defender_clan_id = v_clan.id)
    AND status = 'active'
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Your clan is not in an active war';
  END IF;
  
  -- Determine winner (the other clan)
  IF v_war.attacker_clan_id = v_clan.id THEN
    v_winner_clan_id := v_war.defender_clan_id;
  ELSE
    v_winner_clan_id := v_war.attacker_clan_id;
  END IF;
  
  -- Get winner clan
  SELECT * INTO v_winner_clan FROM clans WHERE id = v_winner_clan_id FOR UPDATE;
  
  -- Calculate gold stolen (25% of losing clan's gold, max 5000)
  v_gold_stolen := LEAST(FLOOR(v_clan.gold * 0.25), 5000);
  
  -- Transfer gold
  UPDATE clans SET gold = gold - v_gold_stolen WHERE id = v_clan.id;
  UPDATE clans SET gold = gold + v_gold_stolen WHERE id = v_winner_clan_id;
  
  -- Update winner clan reputation
  UPDATE clans SET reputation = reputation + 100 WHERE id = v_winner_clan_id;
  UPDATE clans SET reputation = GREATEST(0, reputation - 50) WHERE id = v_clan.id;
  
  -- End war
  UPDATE clan_wars
  SET status = 'ended',
      ended_at = now(),
      winner_clan_id = v_winner_clan_id,
      end_reason = 'surrender'
  WHERE id = v_war.id;
  
  -- Log to world events
  INSERT INTO world_events (event_type, public_text, related_clan_id)
  VALUES (
    'clan_war_ended',
    format('🏳️ [%s] has surrendered to [%s]! %s gold changes hands.',
      v_clan.name,
      v_winner_clan.name,
      v_gold_stolen
    ),
    v_winner_clan_id
  );
  
  RETURN jsonb_build_object(
    'success', true,
    'message', format('Your clan has surrendered. [%s] claims victory and %s gold.', v_winner_clan.name, v_gold_stolen),
    'gold_lost', v_gold_stolen,
    'winner', v_winner_clan.name
  );
END;
$$;

GRANT EXECUTE ON FUNCTION clan_declare_war(uuid, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION clan_respond_to_war(uuid, uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION clan_surrender_war(uuid) TO authenticated;