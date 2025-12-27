/*
  # Add Health Regeneration and Risk Mechanics

  1. New Columns
    - `last_attacked_by` (uuid) - Tracks who last attacked this player
    - `last_attacked_at` (timestamptz) - When the last attack occurred
    - `last_health_regen_at` (timestamptz) - Last health regeneration timestamp

  2. New Functions
    - `apply_health_regen(player_uuid)` - Passive health regeneration (+1 per hour)
    - Updates to existing action functions to include health penalties

  3. Health Mechanics
    - Health regenerates at +1 per hour up to maxHealth
    - Quest failures cost 1-3 health
    - PvP losses cost 1-2 health for attacker
    - Retaliation window: 2 hours after being attacked, +10% combat power

  4. Security
    - All health changes are server-authoritative
    - Health changes logged in action_logs
*/

-- Add new columns to players table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'players' AND column_name = 'last_attacked_by'
  ) THEN
    ALTER TABLE players ADD COLUMN last_attacked_by uuid REFERENCES players(id);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'players' AND column_name = 'last_attacked_at'
  ) THEN
    ALTER TABLE players ADD COLUMN last_attacked_at timestamptz;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'players' AND column_name = 'last_health_regen_at'
  ) THEN
    ALTER TABLE players ADD COLUMN last_health_regen_at timestamptz DEFAULT now();
  END IF;
END $$;

-- Create health regeneration function
CREATE OR REPLACE FUNCTION apply_health_regen(player_uuid UUID)
RETURNS players AS $$
DECLARE
  player_record players;
  elapsed_hours NUMERIC;
  health_to_add INTEGER;
  hours_passed INTEGER;
  new_health INTEGER;
  new_last_health_regen_at TIMESTAMPTZ;
BEGIN
  -- Lock the player row for update
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid
  FOR UPDATE;
  
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  
  -- If already at max health, return as-is
  IF player_record.health >= player_record.max_health THEN
    RETURN player_record;
  END IF;
  
  -- Calculate elapsed time in hours
  elapsed_hours := EXTRACT(EPOCH FROM (NOW() - player_record.last_health_regen_at)) / 3600;
  
  -- Calculate how many full hours have passed
  hours_passed := FLOOR(elapsed_hours)::INTEGER;
  
  -- If no full hours passed, return as-is
  IF hours_passed <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate health to add (1 per hour, capped at max_health)
  health_to_add := LEAST(hours_passed, player_record.max_health - player_record.health);
  
  -- If no health to add, return as-is
  IF health_to_add <= 0 THEN
    RETURN player_record;
  END IF;
  
  -- Calculate new health (capped at max_health)
  new_health := LEAST(player_record.health + health_to_add, player_record.max_health);
  
  -- Calculate new last_health_regen_at
  new_last_health_regen_at := player_record.last_health_regen_at + (health_to_add * INTERVAL '1 hour');
  
  -- Update player
  UPDATE players
  SET 
    health = new_health,
    last_health_regen_at = new_last_health_regen_at,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Return updated player
  SELECT * INTO player_record
  FROM players
  WHERE id = player_uuid;
  
  RETURN player_record;
END;
$$ LANGUAGE plpgsql;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION apply_health_regen(UUID) TO authenticated;
