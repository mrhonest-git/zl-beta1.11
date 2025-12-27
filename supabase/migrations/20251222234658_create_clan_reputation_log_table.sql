/*
  # Create Clan Reputation Log Table

  1. New Tables
    - `clan_reputation_log`
      - `id` (uuid, primary key)
      - `clan_id` (uuid, foreign key to clans)
      - `delta` (integer, change in reputation)
      - `reason` (text, description of change)
      - `details` (jsonb, additional context)
      - `created_at` (timestamptz)

  2. Security
    - Enable RLS on `clan_reputation_log` table
    - Add policy for authenticated users to read their own clan's reputation log
*/

CREATE TABLE IF NOT EXISTS clan_reputation_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  clan_id uuid NOT NULL REFERENCES clans(id) ON DELETE CASCADE,
  delta integer NOT NULL,
  reason text NOT NULL,
  details jsonb DEFAULT '{}'::jsonb,
  created_at timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_clan_reputation_log_clan_id ON clan_reputation_log(clan_id);
CREATE INDEX IF NOT EXISTS idx_clan_reputation_log_created_at ON clan_reputation_log(created_at DESC);

ALTER TABLE clan_reputation_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read own clan reputation log"
  ON clan_reputation_log
  FOR SELECT
  TO authenticated
  USING (
    clan_id IN (
      SELECT clan_id FROM clan_members WHERE player_id = auth.uid()
    )
  );
