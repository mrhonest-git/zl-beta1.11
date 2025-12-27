/*
  # World Events RPC Functions

  ## Overview
  Creates functions to manage world events - fetching recent events and writing new events from server-side operations.

  ## Functions

  ### `get_world_events()`
  Returns the last 30 world events, newest first

  ### `write_world_event()`
  Internal function to write a world event (used by other server functions)

  ## Notes
  - Events are immutable once written
  - Only server-side functions should call write_world_event
*/

-- Function to get recent world events (last 30, newest first)
CREATE OR REPLACE FUNCTION get_world_events()
RETURNS TABLE (
  id uuid,
  created_at timestamptz,
  event_type text,
  public_text text,
  related_player_username text,
  related_clan_name text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT 
    we.id,
    we.created_at,
    we.event_type,
    we.public_text,
    p.username as related_player_username,
    c.name as related_clan_name
  FROM world_events we
  LEFT JOIN players p ON we.related_player_id = p.id
  LEFT JOIN clans c ON we.related_clan_id = c.id
  ORDER BY we.created_at DESC
  LIMIT 30;
END;
$$;

-- Internal function to write a world event
CREATE OR REPLACE FUNCTION write_world_event(
  p_event_type text,
  p_public_text text,
  p_related_player_id uuid DEFAULT NULL,
  p_related_clan_id uuid DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_event_id uuid;
BEGIN
  INSERT INTO world_events (event_type, public_text, related_player_id, related_clan_id)
  VALUES (p_event_type, p_public_text, p_related_player_id, p_related_clan_id)
  RETURNING id INTO v_event_id;
  
  RETURN v_event_id;
END;
$$;