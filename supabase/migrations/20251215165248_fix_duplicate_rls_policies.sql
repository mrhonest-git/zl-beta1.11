/*
  # Fix Duplicate RLS Policies

  1. Changes
    - Fix player_upgrades policies to avoid overlap
      - Keep SELECT policy for reading
      - Change ALL policy to only cover INSERT, UPDATE, DELETE
    - Note: chat_messages has intentional multiple policies (clan chat OR DMs)
    - Note: players UPDATE policies already fixed in previous migration
  
  2. Security
    - Maintains same security posture
    - Eliminates policy conflicts
*/

-- Fix player_upgrades policies
-- Drop the conflicting FOR ALL policy
DROP POLICY IF EXISTS "Only server can update upgrades" ON player_upgrades;

-- Add separate restrictive policies for INSERT, UPDATE, DELETE
CREATE POLICY "Only server can insert upgrades"
  ON player_upgrades FOR INSERT
  TO authenticated
  WITH CHECK (false);

CREATE POLICY "Only server can update upgrades"
  ON player_upgrades FOR UPDATE
  TO authenticated
  USING (false)
  WITH CHECK (false);

CREATE POLICY "Only server can delete upgrades"
  ON player_upgrades FOR DELETE
  TO authenticated
  USING (false);