/*
  # Create News RPC Functions

  1. Functions
    - `get_latest_news` - Get latest news posts (pinned first, then by date)
    - `create_news_post` - Admin function to create a news post
    - `update_news_post` - Admin function to update a news post
    - `delete_news_post` - Admin function to delete a news post
*/

-- Get latest news posts (pinned first, then by date)
CREATE OR REPLACE FUNCTION get_latest_news(p_limit INT DEFAULT 10)
RETURNS TABLE (
  id uuid,
  title text,
  content text,
  created_at timestamptz,
  created_by_username text,
  is_pinned boolean
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    np.id,
    np.title,
    np.content,
    np.created_at,
    p.username as created_by_username,
    np.is_pinned
  FROM news_posts np
  LEFT JOIN players p ON np.created_by = p.id
  WHERE np.expires_at IS NULL OR np.expires_at > now()
  ORDER BY np.is_pinned DESC, np.created_at DESC
  LIMIT p_limit;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create a news post (admin only)
CREATE OR REPLACE FUNCTION create_news_post(
  p_player_id uuid,
  p_title text,
  p_content text,
  p_is_pinned boolean DEFAULT false,
  p_expires_at timestamptz DEFAULT NULL
)
RETURNS jsonb AS $$
DECLARE
  v_is_admin boolean;
  v_post_id uuid;
BEGIN
  -- Check if player is admin
  SELECT is_admin INTO v_is_admin
  FROM players
  WHERE id = p_player_id;

  IF NOT v_is_admin THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'Only admins can create news posts'
    );
  END IF;

  -- Create the news post
  INSERT INTO news_posts (title, content, created_by, is_pinned, expires_at)
  VALUES (p_title, p_content, p_player_id, p_is_pinned, p_expires_at)
  RETURNING id INTO v_post_id;

  RETURN jsonb_build_object(
    'success', true,
    'post_id', v_post_id,
    'message', 'News post created successfully'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Update a news post (admin only)
CREATE OR REPLACE FUNCTION update_news_post(
  p_player_id uuid,
  p_post_id uuid,
  p_title text DEFAULT NULL,
  p_content text DEFAULT NULL,
  p_is_pinned boolean DEFAULT NULL,
  p_expires_at timestamptz DEFAULT NULL
)
RETURNS jsonb AS $$
DECLARE
  v_is_admin boolean;
BEGIN
  -- Check if player is admin
  SELECT is_admin INTO v_is_admin
  FROM players
  WHERE id = p_player_id;

  IF NOT v_is_admin THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'Only admins can update news posts'
    );
  END IF;

  -- Update the news post
  UPDATE news_posts
  SET 
    title = COALESCE(p_title, title),
    content = COALESCE(p_content, content),
    is_pinned = COALESCE(p_is_pinned, is_pinned),
    expires_at = COALESCE(p_expires_at, expires_at)
  WHERE id = p_post_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'News post not found'
    );
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'News post updated successfully'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Delete a news post (admin only)
CREATE OR REPLACE FUNCTION delete_news_post(
  p_player_id uuid,
  p_post_id uuid
)
RETURNS jsonb AS $$
DECLARE
  v_is_admin boolean;
BEGIN
  -- Check if player is admin
  SELECT is_admin INTO v_is_admin
  FROM players
  WHERE id = p_player_id;

  IF NOT v_is_admin THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'Only admins can delete news posts'
    );
  END IF;

  -- Delete the news post
  DELETE FROM news_posts
  WHERE id = p_post_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'success', false,
      'error', 'News post not found'
    );
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'News post deleted successfully'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;