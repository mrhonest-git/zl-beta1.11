/*
  # Fix Global Chat RPC Function Column Names

  1. Changes
    - Update `fetch_global_messages` to use correct player table columns
    - Use `donor_tier` instead of non-existent `is_donor` and `donor_emblem`
*/

-- Function: Fetch recent global messages (fixed column names)
CREATE OR REPLACE FUNCTION fetch_global_messages(p_limit integer DEFAULT 50)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_messages json;
BEGIN
  -- Fetch recent messages with player info
  SELECT json_agg(
    json_build_object(
      'id', gc.id,
      'message', gc.message,
      'created_at', gc.created_at,
      'player', json_build_object(
        'id', p.id,
        'player_id', p.player_id,
        'username', p.username,
        'level', p.level,
        'donor_tier', p.donor_tier
      )
    )
    ORDER BY gc.created_at DESC
  )
  INTO v_messages
  FROM (
    SELECT * FROM global_chat
    ORDER BY created_at DESC
    LIMIT p_limit
  ) gc
  JOIN players p ON p.id = gc.player_id;

  RETURN COALESCE(v_messages, '[]'::json);
END;
$$;