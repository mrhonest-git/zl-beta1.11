/*
  # Fix Function Search Path Security Issue
  
  1. Changes
    - Set explicit search_path for trigger_generate_player_id function
    - This prevents search_path manipulation attacks
  
  2. Security
    - Makes function search_path immutable
    - Follows PostgreSQL security best practices
*/

-- Fix trigger_generate_player_id function with explicit search_path
CREATE OR REPLACE FUNCTION trigger_generate_player_id()
RETURNS TRIGGER 
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.player_id IS NULL OR NEW.player_id = '' THEN
    NEW.player_id := generate_player_id();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;