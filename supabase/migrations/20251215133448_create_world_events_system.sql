/*
  # Create World Events System

  ## Overview
  Creates a read-only world events feed that displays system-generated events like player deaths, clan activities, and age transitions.

  ## New Tables
  
  ### `world_events`
  - `id` (uuid, primary key) - Unique event identifier
  - `created_at` (timestamptz) - When the event occurred
  - `event_type` (text) - Type of event (player_incapacitated, player_killed, clan_created, clan_disbanded, clan_rally, age_start, age_end)
  - `public_text` (text) - The bulletin text to display to all players
  - `related_player_id` (uuid, nullable) - Reference to involved player if applicable
  - `related_clan_id` (uuid, nullable) - Reference to involved clan if applicable

  ## Security
  - Enable RLS on world_events
  - All authenticated users can read events
  - No one can insert/update/delete directly (only via server functions)

  ## Indexes
  - Index on created_at for efficient sorting
  - Index on event_type for filtering
*/

-- Create world_events table
CREATE TABLE IF NOT EXISTS world_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz DEFAULT now(),
  event_type text NOT NULL,
  public_text text NOT NULL,
  related_player_id uuid REFERENCES players(id) ON DELETE SET NULL,
  related_clan_id uuid REFERENCES clans(id) ON DELETE SET NULL
);

-- Enable RLS
ALTER TABLE world_events ENABLE ROW LEVEL SECURITY;

-- All authenticated users can read world events
CREATE POLICY "Anyone can read world events"
  ON world_events
  FOR SELECT
  TO authenticated
  USING (true);

-- No direct insert/update/delete policies (only via functions)

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_world_events_created_at ON world_events(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_world_events_type ON world_events(event_type);
CREATE INDEX IF NOT EXISTS idx_world_events_player ON world_events(related_player_id);
CREATE INDEX IF NOT EXISTS idx_world_events_clan ON world_events(related_clan_id);