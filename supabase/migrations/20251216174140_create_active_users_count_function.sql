/*
  # Add Active Users Count Function

  1. New Functions
    - `get_active_users_count` - Returns count of users active in last 30 days
      - Uses `last_turn_at` timestamp to determine activity
      - Returns integer count
  
  2. Security
    - Function is accessible to authenticated users
    - No sensitive data exposed, only aggregate count
*/

CREATE OR REPLACE FUNCTION get_active_users_count()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN (
    SELECT COUNT(*)::INTEGER
    FROM players
    WHERE last_turn_at >= NOW() - INTERVAL '30 days'
  );
END;
$$;

-- Allow authenticated users to call this function
GRANT EXECUTE ON FUNCTION get_active_users_count() TO authenticated;