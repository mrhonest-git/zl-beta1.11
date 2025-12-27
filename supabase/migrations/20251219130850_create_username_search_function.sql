/*
  # Create Username Search Function

  1. New Functions
    - `search_usernames` - Search for usernames with autocomplete
      - Takes search query parameter
      - Returns matching usernames (case-insensitive)
      - Excludes current user
      - Limits to 10 results for performance
      - Orders by exact match first, then username alphabetically

  2. Security
    - Function is SECURITY DEFINER but only returns public username data
    - Accessible to authenticated users only
*/

CREATE OR REPLACE FUNCTION search_usernames(search_query text)
RETURNS TABLE(username text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN QUERY
  SELECT p.username
  FROM players p
  WHERE p.id != auth.uid()
    AND p.username ILIKE search_query || '%'
  ORDER BY 
    CASE WHEN p.username ILIKE search_query THEN 0 ELSE 1 END,
    p.username
  LIMIT 10;
END;
$$;
