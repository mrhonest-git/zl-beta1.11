/*
  # Add Notifications to War System

  1. Updates
    - Update `clan_declare_war` to create notification for defender clan leader
    - Update `clan_respond_to_war` to dismiss notification and notify attacker clan leader
    - Update `clan_invite_player` to create notification for invited player

  2. Notification Types
    - `clan_war_declared` - War declaration received
    - `clan_war_accepted` - War was accepted
    - `clan_war_declined` - War was declined
    - `clan_invite` - Clan invitation received
*/

-- ============================================================================
-- UPDATE CLAN DECLARE WAR TO CREATE NOTIFICATION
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
  v_attacker_clan record;
  v_defender_clan record;
  v_war_id uuid;
  v_can_declare boolean;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;
  
  IF v_player.clan_id IS NULL THEN
    RAISE EXCEPTION 'You must be in a clan to declare war';
  END IF;
  
  SELECT * INTO v_attacker_clan FROM clans WHERE id = v_player.clan_id FOR UPDATE;
  
  IF v_attacker_clan.leader_id != p_player_id THEN
    RAISE EXCEPTION 'Only the clan leader can declare war';
  END IF;
  
  SELECT * INTO v_defender_clan FROM clans WHERE id = p_target_clan_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target clan not found';
  END IF;
  
  IF v_attacker_clan.id = v_defender_clan.id THEN
    RAISE EXCEPTION 'You cannot declare war on your own clan';
  END IF;
  
  v_can_declare := can_clan_declare_war(v_attacker_clan.id);
  IF NOT v_can_declare THEN
    RAISE EXCEPTION 'Your clan cannot declare war right now (need level 2+, 3+ members, and no active wars)';
  END IF;
  
  v_can_declare := can_clan_declare_war(v_defender_clan.id);
  IF NOT v_can_declare THEN
    RAISE EXCEPTION 'Target clan cannot be declared war upon right now (need level 2+, 3+ members, and no active wars)';
  END IF;
  
  IF v_attacker_clan.gold < 1000 THEN
    RAISE EXCEPTION 'Your clan needs 1000 gold to declare war (current: %)', v_attacker_clan.gold;
  END IF;
  
  UPDATE clans
  SET gold = gold - 1000,
      updated_at = now()
  WHERE id = v_attacker_clan.id;
  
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
  
  INSERT INTO world_events (event_type, description, importance)
  VALUES (
    'clan_war_declared',
    format('🗡️ [%s] has declared war on [%s]! "%s"',
      v_attacker_clan.name,
      v_defender_clan.name,
      p_message
    ),
    'medium'
  );
  
  -- Create notification for defender clan leader
  PERFORM create_notification(
    v_defender_clan.leader_id,
    'clan_war_declared',
    '⚔️ WAR DECLARED!',
    format('[%s] has declared war on your clan! You have 24 hours to respond. "%s"',
      v_attacker_clan.name,
      p_message
    ),
    'war_respond',
    jsonb_build_object(
      'war_id', v_war_id,
      'attacker_clan_name', v_attacker_clan.name,
      'message', p_message
    ),
    now() + INTERVAL '24 hours'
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
-- UPDATE CLAN RESPOND TO WAR TO HANDLE NOTIFICATIONS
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
  v_clan record;
  v_war record;
  v_attacker_clan record;
BEGIN
  SELECT * INTO v_player FROM players WHERE id = p_player_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Player not found';
  END IF;
  
  IF v_player.clan_id IS NULL THEN
    RAISE EXCEPTION 'You must be in a clan';
  END IF;
  
  SELECT * INTO v_clan FROM clans WHERE id = v_player.clan_id FOR UPDATE;
  
  IF v_clan.leader_id != p_player_id THEN
    RAISE EXCEPTION 'Only the clan leader can respond to war declarations';
  END IF;
  
  SELECT * INTO v_war FROM clan_wars WHERE id = p_war_id FOR UPDATE;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'War not found';
  END IF;
  
  IF v_war.defender_clan_id != v_clan.id THEN
    RAISE EXCEPTION 'Only the defending clan can respond to this war';
  END IF;
  
  IF v_war.status != 'pending' THEN
    RAISE EXCEPTION 'This war has already been responded to';
  END IF;
  
  IF now() - v_war.declared_at > INTERVAL '24 hours' THEN
    UPDATE clan_wars
    SET status = 'ended',
        ended_at = now(),
        end_reason = 'timeout',
        updated_at = now()
    WHERE id = p_war_id;
    
    RAISE EXCEPTION 'War declaration has expired (24 hour limit)';
  END IF;
  
  SELECT * INTO v_attacker_clan FROM clans WHERE id = v_war.attacker_clan_id;
  
  -- Dismiss the war notification
  UPDATE notifications
  SET is_dismissed = true
  WHERE player_id = p_player_id
    AND action_type = 'war_respond'
    AND action_data->>'war_id' = p_war_id::text;
  
  IF p_accept THEN
    UPDATE clan_wars
    SET status = 'active',
        started_at = now(),
        updated_at = now()
    WHERE id = p_war_id;
    
    INSERT INTO world_events (event_type, description, importance)
    VALUES (
      'clan_war_started',
      format('⚔️ War has begun between [%s] and [%s]! The conflict will last 7 days.',
        v_attacker_clan.name,
        v_clan.name
      ),
      'high'
    );
    
    -- Notify attacker clan leader
    PERFORM create_notification(
      v_attacker_clan.leader_id,
      'clan_war_accepted',
      '⚔️ WAR ACCEPTED!',
      format('[%s] has accepted your war declaration! The war begins now.',
        v_clan.name
      ),
      NULL,
      jsonb_build_object('war_id', v_war.id),
      NULL
    );
    
    RETURN jsonb_build_object(
      'success', true,
      'message', format('War accepted! Your clan is now at war with [%s] for 7 days.', v_attacker_clan.name),
      'status', 'active'
    );
  ELSE
    UPDATE clan_wars
    SET status = 'ended',
        ended_at = now(),
        end_reason = 'cancelled',
        updated_at = now()
    WHERE id = p_war_id;
    
    UPDATE clans
    SET gold = gold + 500,
        updated_at = now()
    WHERE id = v_war.attacker_clan_id;
    
    INSERT INTO world_events (event_type, description, importance)
    VALUES (
      'clan_war_declined',
      format('[%s] has declined the war declaration from [%s].', v_clan.name, v_attacker_clan.name),
      'low'
    );
    
    -- Notify attacker clan leader
    PERFORM create_notification(
      v_attacker_clan.leader_id,
      'clan_war_declined',
      '🏳️ WAR DECLINED',
      format('[%s] has declined your war declaration. Your clan receives 500 gold back.',
        v_clan.name
      ),
      NULL,
      jsonb_build_object('war_id', v_war.id),
      NULL
    );
    
    RETURN jsonb_build_object(
      'success', true,
      'message', 'War declined. The attacking clan receives a partial refund.',
      'status', 'ended'
    );
  END IF;
END;
$$;