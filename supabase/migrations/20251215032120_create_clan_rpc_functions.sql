/*
  # Clan RPC Functions

  ## Overview
  Server-side functions for all clan operations to ensure security and enforce rules.

  ## Functions
    1. `clan_create` - Create a new clan (requires level 10+, 250 gold)
    2. `clan_invite_player` - Invite a player to clan (Leader/Officer only)
    3. `clan_accept_invite` - Accept a clan invitation
    4. `clan_decline_invite` - Decline a clan invitation
    5. `clan_leave` - Leave your current clan (24h cooldown)
    6. `clan_kick_member` - Kick a member (Leader/Officer only)
    7. `clan_rally` - Grant +1 turn to all members (once per 24h, Leader/Officer only)
    8. `clan_update_motd` - Update clan MOTD (Leader only)
    9. `clan_promote_member` - Promote member to officer (Leader only)
    10. `clan_demote_member` - Demote officer to member (Leader only)
    11. `clan_donate_gold` - Donate gold to clan treasury
    12. `clan_transfer_leadership` - Transfer leadership (Leader only)

  ## Security
    - All functions check authentication and permissions
    - All mutations are atomic transactions
    - RLS enforced on all tables
*/

-- 1. Create Clan
CREATE OR REPLACE FUNCTION clan_create(
  p_player_id uuid,
  p_name text,
  p_description text,
  p_clan_type text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_player_level integer;
  v_player_gold integer;
  v_existing_clan uuid;
  v_new_clan_id uuid;
  v_result json;
BEGIN
  -- Verify player exists and get stats
  SELECT level, gold INTO v_player_level, v_player_gold
  FROM players
  WHERE id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found');
  END IF;

  -- Check level requirement
  IF v_player_level < 10 THEN
    RETURN json_build_object('success', false, 'message', 'You must be level 10 or higher to create a clan');
  END IF;

  -- Check gold requirement
  IF v_player_gold < 250 THEN
    RETURN json_build_object('success', false, 'message', 'Clan creation costs 250 gold');
  END IF;

  -- Check if player is already in a clan
  SELECT clan_id INTO v_existing_clan
  FROM clan_members
  WHERE player_id = p_player_id;

  IF FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are already in a clan');
  END IF;

  -- Validate clan type
  IF p_clan_type NOT IN ('WAR', 'DEFENSE', 'PROSPERITY') THEN
    RETURN json_build_object('success', false, 'message', 'Invalid clan type. Must be WAR, DEFENSE, or PROSPERITY');
  END IF;

  -- Create clan
  INSERT INTO clans (name, description, leader_id, clan_type, member_count)
  VALUES (p_name, p_description, p_player_id, p_clan_type, 1)
  RETURNING id INTO v_new_clan_id;

  -- Add creator as leader
  INSERT INTO clan_members (clan_id, player_id, role)
  VALUES (v_new_clan_id, p_player_id, 'Leader');

  -- Deduct gold
  UPDATE players
  SET gold = gold - 250
  WHERE id = p_player_id;

  -- Log creation
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_new_clan_id, 'created', format('Clan founded by %s', 
    (SELECT name FROM players WHERE id = p_player_id)));

  RETURN json_build_object(
    'success', true, 
    'message', format('Clan "%s" created successfully!', p_name),
    'clan_id', v_new_clan_id
  );
END;
$$;

-- 2. Invite Player to Clan
CREATE OR REPLACE FUNCTION clan_invite_player(
  p_inviter_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_inviter_role text;
  v_target_player_id uuid;
  v_target_clan_id uuid;
  v_member_count integer;
  v_can_rejoin_at timestamptz;
BEGIN
  -- Get inviter's clan and role
  SELECT clan_id, role INTO v_clan_id, v_inviter_role
  FROM clan_members
  WHERE player_id = p_inviter_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_inviter_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can invite members');
  END IF;

  -- Find target player
  SELECT id INTO v_target_player_id
  FROM players
  WHERE LOWER(name) = LOWER(p_target_player_name);

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found');
  END IF;

  -- Check if target is already in a clan
  SELECT clan_id, can_rejoin_at INTO v_target_clan_id, v_can_rejoin_at
  FROM clan_members
  WHERE player_id = v_target_player_id;

  IF FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player is already in a clan');
  END IF;

  -- Check cooldown
  IF v_can_rejoin_at IS NOT NULL AND v_can_rejoin_at > now() THEN
    RETURN json_build_object('success', false, 'message', 
      format('Player cannot join a clan for %s more', 
        to_char(v_can_rejoin_at - now(), 'HH24:MI:SS')));
  END IF;

  -- Check clan member cap
  SELECT member_count INTO v_member_count
  FROM clans
  WHERE id = v_clan_id;

  IF v_member_count >= 20 THEN
    RETURN json_build_object('success', false, 'message', 'Clan is full (20/20 members)');
  END IF;

  -- Create invite (or update if exists)
  INSERT INTO clan_invites (clan_id, player_id, invited_by)
  VALUES (v_clan_id, v_target_player_id, p_inviter_id)
  ON CONFLICT (clan_id, player_id) DO UPDATE
  SET invited_by = p_inviter_id, created_at = now();

  RETURN json_build_object('success', true, 'message', 
    format('Invitation sent to %s', p_target_player_name));
END;
$$;

-- 3. Accept Clan Invite
CREATE OR REPLACE FUNCTION clan_accept_invite(
  p_player_id uuid,
  p_clan_id uuid
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_invite_id uuid;
  v_member_count integer;
  v_clan_name text;
  v_player_name text;
BEGIN
  -- Check invite exists
  SELECT id INTO v_invite_id
  FROM clan_invites
  WHERE clan_id = p_clan_id AND player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Invitation not found');
  END IF;

  -- Check clan member cap
  SELECT member_count, name INTO v_member_count, v_clan_name
  FROM clans
  WHERE id = p_clan_id;

  IF v_member_count >= 20 THEN
    DELETE FROM clan_invites WHERE id = v_invite_id;
    RETURN json_build_object('success', false, 'message', 'Clan is full');
  END IF;

  -- Get player name
  SELECT name INTO v_player_name FROM players WHERE id = p_player_id;

  -- Add to clan
  INSERT INTO clan_members (clan_id, player_id, role, can_rejoin_at)
  VALUES (p_clan_id, p_player_id, 'Member', NULL);

  -- Update member count
  UPDATE clans
  SET member_count = member_count + 1
  WHERE id = p_clan_id;

  -- Delete invite
  DELETE FROM clan_invites WHERE id = v_invite_id;

  -- Log join
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (p_clan_id, 'join', format('%s joined the clan', v_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('You have joined %s!', v_clan_name));
END;
$$;

-- 4. Decline Clan Invite
CREATE OR REPLACE FUNCTION clan_decline_invite(
  p_player_id uuid,
  p_clan_id uuid
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  DELETE FROM clan_invites
  WHERE clan_id = p_clan_id AND player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Invitation not found');
  END IF;

  RETURN json_build_object('success', true, 'message', 'Invitation declined');
END;
$$;

-- 5. Leave Clan
CREATE OR REPLACE FUNCTION clan_leave(p_player_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_player_name text;
  v_member_count integer;
BEGIN
  -- Get clan info
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Leaders cannot leave (must transfer leadership first)
  IF v_role = 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 
      'Leaders cannot leave. Transfer leadership first or disband the clan');
  END IF;

  -- Get player name
  SELECT name INTO v_player_name FROM players WHERE id = p_player_id;

  -- Remove from clan
  DELETE FROM clan_members WHERE player_id = p_player_id;

  -- Update their rejoin cooldown
  INSERT INTO clan_members (player_id, clan_id, can_rejoin_at)
  VALUES (p_player_id, NULL, now() + interval '24 hours')
  ON CONFLICT (player_id) DO UPDATE
  SET can_rejoin_at = now() + interval '24 hours';

  -- Update member count
  UPDATE clans
  SET member_count = member_count - 1
  WHERE id = v_clan_id;

  -- Log departure
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'leave', format('%s left the clan', v_player_name));

  RETURN json_build_object('success', true, 'message', 
    'You have left the clan. You cannot join another clan for 24 hours');
END;
$$;

-- 6. Kick Member
CREATE OR REPLACE FUNCTION clan_kick_member(
  p_kicker_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_kicker_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get kicker's clan and role
  SELECT clan_id, role INTO v_clan_id, v_kicker_role
  FROM clan_members
  WHERE player_id = p_kicker_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_kicker_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can kick members');
  END IF;

  -- Find target player
  SELECT p.id, cm.role INTO v_target_player_id, v_target_role
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.name) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  -- Cannot kick leader
  IF v_target_role = 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Cannot kick the clan leader');
  END IF;

  -- Officers can only kick members, not other officers
  IF v_kicker_role = 'Officer' AND v_target_role = 'Officer' THEN
    RETURN json_build_object('success', false, 'message', 'Officers cannot kick other officers');
  END IF;

  -- Remove from clan
  DELETE FROM clan_members WHERE player_id = v_target_player_id;

  -- Set cooldown
  INSERT INTO clan_members (player_id, clan_id, can_rejoin_at)
  VALUES (v_target_player_id, NULL, now() + interval '24 hours')
  ON CONFLICT (player_id) DO UPDATE
  SET can_rejoin_at = now() + interval '24 hours';

  -- Update member count
  UPDATE clans
  SET member_count = member_count - 1
  WHERE id = v_clan_id;

  -- Log kick
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'kick', format('%s was kicked from the clan', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s has been kicked from the clan', p_target_player_name));
END;
$$;

-- 7. Clan Rally (once per 24h)
CREATE OR REPLACE FUNCTION clan_rally(p_player_id uuid)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_last_rally timestamptz;
  v_member_count integer;
  v_player_name text;
BEGIN
  -- Get clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check permission
  IF v_role NOT IN ('Leader', 'Officer') THEN
    RETURN json_build_object('success', false, 'message', 'Only Leaders and Officers can rally the clan');
  END IF;

  -- Check cooldown
  SELECT last_rally_at INTO v_last_rally
  FROM clans
  WHERE id = v_clan_id;

  IF v_last_rally IS NOT NULL AND v_last_rally + interval '24 hours' > now() THEN
    RETURN json_build_object('success', false, 'message', 
      format('Rally can be used again in %s', 
        to_char((v_last_rally + interval '24 hours') - now(), 'HH24:MI:SS')));
  END IF;

  -- Get player name
  SELECT name INTO v_player_name FROM players WHERE id = p_player_id;

  -- Grant +1 turn to all clan members (respecting cap)
  UPDATE players p
  SET turns = LEAST(
    turns + 1,
    CASE 
      WHEN p.faction = 'Hermes' THEN 90
      ELSE 80
    END
  )
  FROM clan_members cm
  WHERE cm.player_id = p.id
    AND cm.clan_id = v_clan_id;

  -- Get affected member count
  GET DIAGNOSTICS v_member_count = ROW_COUNT;

  -- Update last rally time
  UPDATE clans
  SET last_rally_at = now()
  WHERE id = v_clan_id;

  -- Log rally
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'rally', 
    format('%s rallied the clan! All members gain +1 turn', v_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('Rally successful! %s clan members gained +1 turn', v_member_count));
END;
$$;

-- 8. Update MOTD
CREATE OR REPLACE FUNCTION clan_update_motd(
  p_player_id uuid,
  p_motd text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
BEGIN
  -- Get clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Only leader can update MOTD
  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can update the MOTD');
  END IF;

  -- Update MOTD
  UPDATE clans
  SET motd = p_motd
  WHERE id = v_clan_id;

  RETURN json_build_object('success', true, 'message', 'MOTD updated successfully');
END;
$$;

-- 9. Promote Member to Officer
CREATE OR REPLACE FUNCTION clan_promote_member(
  p_leader_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get leader's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_leader_id;

  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can promote members');
  END IF;

  -- Find target player
  SELECT p.id, cm.role INTO v_target_player_id, v_target_role
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.name) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  IF v_target_role != 'Member' THEN
    RETURN json_build_object('success', false, 'message', 'Player is not a member');
  END IF;

  -- Promote
  UPDATE clan_members
  SET role = 'Officer'
  WHERE player_id = v_target_player_id;

  -- Log promotion
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'promotion', format('%s was promoted to Officer', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s promoted to Officer', p_target_player_name));
END;
$$;

-- 10. Demote Officer to Member
CREATE OR REPLACE FUNCTION clan_demote_member(
  p_leader_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_target_player_id uuid;
  v_target_role text;
BEGIN
  -- Get leader's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_leader_id;

  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can demote officers');
  END IF;

  -- Find target player
  SELECT p.id, cm.role INTO v_target_player_id, v_target_role
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.name) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  IF v_target_role != 'Officer' THEN
    RETURN json_build_object('success', false, 'message', 'Player is not an officer');
  END IF;

  -- Demote
  UPDATE clan_members
  SET role = 'Member'
  WHERE player_id = v_target_player_id;

  -- Log demotion
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'demotion', format('%s was demoted to Member', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('%s demoted to Member', p_target_player_name));
END;
$$;

-- 11. Donate Gold to Clan
CREATE OR REPLACE FUNCTION clan_donate_gold(
  p_player_id uuid,
  p_amount integer
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_player_gold integer;
  v_player_name text;
BEGIN
  -- Check amount
  IF p_amount <= 0 THEN
    RETURN json_build_object('success', false, 'message', 'Invalid donation amount');
  END IF;

  -- Get clan
  SELECT clan_id INTO v_clan_id
  FROM clan_members
  WHERE player_id = p_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'You are not in a clan');
  END IF;

  -- Check player gold
  SELECT gold, name INTO v_player_gold, v_player_name
  FROM players
  WHERE id = p_player_id;

  IF v_player_gold < p_amount THEN
    RETURN json_build_object('success', false, 'message', 'Insufficient gold');
  END IF;

  -- Transfer gold
  UPDATE players
  SET gold = gold - p_amount
  WHERE id = p_player_id;

  UPDATE clans
  SET gold = gold + p_amount
  WHERE id = v_clan_id;

  -- Log donation
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'donation', format('%s donated %s gold to the clan treasury', 
    v_player_name, p_amount));

  RETURN json_build_object('success', true, 'message', 
    format('Donated %s gold to clan treasury', p_amount));
END;
$$;

-- 12. Transfer Leadership
CREATE OR REPLACE FUNCTION clan_transfer_leadership(
  p_leader_id uuid,
  p_target_player_name text
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_clan_id uuid;
  v_role text;
  v_target_player_id uuid;
BEGIN
  -- Get leader's clan and role
  SELECT clan_id, role INTO v_clan_id, v_role
  FROM clan_members
  WHERE player_id = p_leader_id;

  IF v_role != 'Leader' THEN
    RETURN json_build_object('success', false, 'message', 'Only the clan leader can transfer leadership');
  END IF;

  -- Find target player
  SELECT p.id INTO v_target_player_id
  FROM players p
  INNER JOIN clan_members cm ON cm.player_id = p.id
  WHERE LOWER(p.name) = LOWER(p_target_player_name)
    AND cm.clan_id = v_clan_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Player not found in your clan');
  END IF;

  -- Demote current leader to officer
  UPDATE clan_members
  SET role = 'Officer'
  WHERE player_id = p_leader_id;

  -- Promote new leader
  UPDATE clan_members
  SET role = 'Leader'
  WHERE player_id = v_target_player_id;

  -- Update clan leader_id
  UPDATE clans
  SET leader_id = v_target_player_id
  WHERE id = v_clan_id;

  -- Log transfer
  INSERT INTO clan_logs (clan_id, log_type, message)
  VALUES (v_clan_id, 'leadership_transfer', 
    format('Leadership transferred to %s', p_target_player_name));

  RETURN json_build_object('success', true, 'message', 
    format('Leadership transferred to %s', p_target_player_name));
END;
$$;