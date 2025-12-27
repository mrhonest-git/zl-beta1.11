/*
  # Create Rules System

  1. New Tables
    - `game_rules`
      - `id` (uuid, primary key) - Single row for global rules
      - `content` (text) - The rules text content
      - `updated_at` (timestamptz) - Last time rules were updated
      - `updated_by` (uuid) - Admin who last updated the rules
    
    - `player_rules_acceptance`
      - `player_id` (uuid, primary key, foreign key to players)
      - `accepted_at` (timestamptz) - When player accepted rules
      - `rules_version_at_acceptance` (timestamptz) - Which version they accepted

  2. Security
    - Enable RLS on both tables
    - Anyone can read game_rules
    - Only admins can update game_rules
    - Players can read their own acceptance record
    - Players can insert their own acceptance record
    - No one can delete acceptance records

  3. Data
    - Insert default rules content
*/

-- Create game_rules table
CREATE TABLE IF NOT EXISTS game_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  content text NOT NULL,
  updated_at timestamptz DEFAULT now(),
  updated_by uuid REFERENCES players(id)
);

-- Create player_rules_acceptance table
CREATE TABLE IF NOT EXISTS player_rules_acceptance (
  player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
  accepted_at timestamptz DEFAULT now(),
  rules_version_at_acceptance timestamptz NOT NULL
);

-- Enable RLS
ALTER TABLE game_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE player_rules_acceptance ENABLE ROW LEVEL SECURITY;

-- RLS Policies for game_rules
CREATE POLICY "Anyone can read game rules"
  ON game_rules
  FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Only admins can update rules"
  ON game_rules
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );

-- RLS Policies for player_rules_acceptance
CREATE POLICY "Players can read own acceptance"
  ON player_rules_acceptance
  FOR SELECT
  TO authenticated
  USING (player_id = auth.uid());

CREATE POLICY "Players can insert own acceptance"
  ON player_rules_acceptance
  FOR INSERT
  TO authenticated
  WITH CHECK (player_id = auth.uid());

-- Insert default rules content
INSERT INTO game_rules (content, updated_at)
VALUES (
  E'RULES & EXPECTATIONS\n\n1. ONE ACCOUNT PER PLAYER\nMultiple accounts are strictly forbidden. Violators will be banned.\n\n2. NO HARASSMENT\nRespect other players. Harassment, spam, or abuse in DMs/clan chat will not be tolerated.\n\n3. NO EXPLOITS\nBug abuse, exploits, or cheating may result in stat resets or permanent bans.\n\n4. ADMIN DECISIONS ARE FINAL\nDisagreements can be discussed, but ultimately admin decisions stand.\n\n5. PLAY FAIR\nThis is a competitive game. Play hard, but play fair.',
  now()
)
ON CONFLICT DO NOTHING;