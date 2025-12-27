/*
  # Fix Turn Cap to 100 Maximum

  ## Overview
  Enforces a hard cap of 100 turns across all systems to prevent unlimited turn accumulation.
  
  ## Changes
  - Updates apply_turn_regen to cap at 100 turns
  - Updates apply_turn_and_hp_regen to cap at 100 turns (was 80)
  - Adds CHECK constraint to players table to enforce 100 turn maximum
  - Updates admin adjust turns function to respect cap
  
  ## Security
  - No security changes, maintains existing permissions
*/

-- Update apply_turn_regen to ensure 100 turn cap
CREATE OR REPLACE FUNCTION apply_turn_regen(player_uuid UUID)
RETURNS players AS $$
DECLARE
  player_record players;
  elapsed_minutes NUMERIC;
  turns_to_add INTEGER;
  intervals_passed INTEGER;
  new_turns INTEGER;
  new_last_turn_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  elapsed_minutes := EXTRACT(EPOCH FROM (NOW() - player_record.last_turn_at)) / 60;
  intervals_passed := FLOOR(elapsed_minutes / 12)::INTEGER;
  
  IF intervals_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Cap at 100 turns maximum
  turns_to_add := LEAST(intervals_passed, 100 - player_record.turns);
  
  IF turns_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Hard cap at 100 turns
  new_turns := LEAST(player_record.turns + turns_to_add, 100);
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '12 minutes');
  
  UPDATE players
  SET 
    turns = new_turns,
    last_turn_at = new_last_turn_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public;

-- Update apply_turn_and_hp_regen to cap at 100 turns (was 80)
CREATE OR REPLACE FUNCTION apply_turn_and_hp_regen(p_player_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_last_regen timestamptz;
  v_last_hp_regen timestamptz;
  v_current_turns integer;
  v_current_health integer;
  v_max_health integer;
  v_minutes_passed numeric;
  v_hp_minutes_passed numeric;
  v_turns_to_add integer;
  v_hp_to_add integer;
BEGIN
  SELECT last_turn_at, last_health_regen, turns, health, max_health
  INTO v_last_regen, v_last_hp_regen, v_current_turns, v_current_health, v_max_health
  FROM players
  WHERE id = p_player_id;

  -- Calculate turn regeneration (1 turn per 12 minutes, cap at 100)
  v_minutes_passed := EXTRACT(EPOCH FROM (now() - v_last_regen)) / 60;
  v_turns_to_add := LEAST(FLOOR(v_minutes_passed / 12), 100 - v_current_turns);

  -- Calculate HP regeneration (1 HP per 60 minutes)
  v_hp_minutes_passed := EXTRACT(EPOCH FROM (now() - COALESCE(v_last_hp_regen, v_last_regen))) / 60;
  v_hp_to_add := LEAST(FLOOR(v_hp_minutes_passed / 60), v_max_health - v_current_health);

  IF v_turns_to_add > 0 OR v_hp_to_add > 0 THEN
    UPDATE players
    SET 
      -- Hard cap at 100 turns
      turns = LEAST(turns + v_turns_to_add, 100),
      health = LEAST(health + v_hp_to_add, max_health),
      last_turn_at = CASE 
        WHEN v_turns_to_add > 0 THEN now() 
        ELSE last_turn_at 
      END,
      last_health_regen = CASE 
        WHEN v_hp_to_add > 0 THEN now() 
        ELSE COALESCE(last_health_regen, now())
      END
    WHERE id = p_player_id;
  END IF;
END;
$$;

-- Add CHECK constraint to enforce 100 turn maximum at database level
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint 
    WHERE conname = 'players_turns_max_check'
  ) THEN
    ALTER TABLE players ADD CONSTRAINT players_turns_max_check CHECK (turns <= 100);
  END IF;
END $$;

-- Update check_turn_regen to show 100 as max
CREATE OR REPLACE FUNCTION check_turn_regen(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  player_record players;
  elapsed_minutes NUMERIC;
  intervals_passed INTEGER;
  turns_to_add INTEGER;
  new_turns INTEGER;
  new_last_turn_at TIMESTAMPTZ;
BEGIN
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  IF NOT FOUND THEN
    RETURN json_build_object(
      'error', 'Player not found'
    );
  END IF;
  
  elapsed_minutes := EXTRACT(EPOCH FROM (NOW() - player_record.last_turn_at)) / 60;
  intervals_passed := FLOOR(elapsed_minutes / 12)::INTEGER;
  turns_to_add := LEAST(intervals_passed, 100 - player_record.turns);
  new_turns := LEAST(player_record.turns + turns_to_add, 100);
  new_last_turn_at := player_record.last_turn_at + (turns_to_add * INTERVAL '12 minutes');
  
  RETURN json_build_object(
    'current_turns', player_record.turns,
    'elapsed_minutes', elapsed_minutes,
    'intervals_passed', intervals_passed,
    'turns_to_add', turns_to_add,
    'new_turns', new_turns,
    'current_last_turn_at', player_record.last_turn_at,
    'new_last_turn_at', new_last_turn_at,
    'time_until_next_turn', CASE 
      WHEN new_turns >= 100 THEN 'At maximum'
      ELSE (12 - (elapsed_minutes::NUMERIC % 12))::TEXT || ' minutes'
    END
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public;

-- Update admin adjust turns to respect cap
CREATE OR REPLACE FUNCTION admin_adjust_turns(
  p_admin_player_id UUID,
  p_target_player_id INTEGER,
  p_turn_adjustment INTEGER,
  p_reason TEXT
)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_admin BOOLEAN;
  v_target_uuid UUID;
  v_target_username TEXT;
  v_admin_username TEXT;
  v_old_turns INTEGER;
  v_new_turns INTEGER;
BEGIN
  SELECT is_admin, username INTO v_is_admin, v_admin_username
  FROM players
  WHERE id = p_admin_player_id;

  IF NOT v_is_admin THEN
    RETURN json_build_object('success', false, 'message', 'Unauthorized: Admin access required');
  END IF;

  SELECT id, username, turns INTO v_target_uuid, v_target_username, v_old_turns
  FROM players
  WHERE player_id = p_target_player_id;

  IF NOT FOUND THEN
    RETURN json_build_object('success', false, 'message', 'Target player not found');
  END IF;

  -- Calculate new turns and cap at 100
  v_new_turns := LEAST(GREATEST(0, v_old_turns + p_turn_adjustment), 100);

  UPDATE players
  SET turns = v_new_turns,
      updated_at = NOW()
  WHERE id = v_target_uuid;

  INSERT INTO admin_logs (admin_id, action_type, target_player_id, details, created_at)
  VALUES (
    p_admin_player_id,
    'adjust_turns',
    v_target_uuid,
    json_build_object(
      'target_username', v_target_username,
      'old_turns', v_old_turns,
      'new_turns', v_new_turns,
      'adjustment', p_turn_adjustment,
      'reason', p_reason
    ),
    NOW()
  );

  RETURN json_build_object(
    'success', true,
    'message', format('Adjusted turns for %s from %s to %s (capped at 100)', v_target_username, v_old_turns, v_new_turns)
  );
END;
$$;

GRANT EXECUTE ON FUNCTION admin_adjust_turns(uuid, integer, integer, text) TO authenticated;