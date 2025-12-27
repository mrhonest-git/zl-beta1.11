/*
  # Add RLS Policies for dm_rate_limits

  1. Changes
    - Add policies to dm_rate_limits table
    - Table is managed by system functions only
    - Users cannot directly access or modify
  
  2. Security
    - Prevents direct user access
    - Only SECURITY DEFINER functions can manage rate limits
*/

-- Add restrictive policies for dm_rate_limits
-- Users cannot read rate limit data directly
CREATE POLICY "No direct read access to rate limits"
  ON dm_rate_limits FOR SELECT
  TO authenticated
  USING (false);

-- Users cannot insert rate limit data directly
CREATE POLICY "No direct insert access to rate limits"
  ON dm_rate_limits FOR INSERT
  TO authenticated
  WITH CHECK (false);

-- Users cannot update rate limit data directly
CREATE POLICY "No direct update access to rate limits"
  ON dm_rate_limits FOR UPDATE
  TO authenticated
  USING (false)
  WITH CHECK (false);

-- Users cannot delete rate limit data directly
CREATE POLICY "No direct delete access to rate limits"
  ON dm_rate_limits FOR DELETE
  TO authenticated
  USING (false);