/*
  # Create Clan Reputation System

  1. Changes
    - Add `reputation` column to clans table (tracks prestige from PvP victories)
    - Add `last_reputation_decay` column for daily decay tracking
    - Create function for daily reputation decay (1% per day)
    - Reputation is earned through PvP victories against other clans
    - Higher level targets give more reputation
    - No mechanical buffs, purely for prestige and rivalries

  2. Reputation Mechanics
    - Base gain on PvP win: 10 reputation
    - Bonus for level difference: +2 per level above attacker
    - Daily decay: -1% of current reputation (minimum -1)
    - Only awarded for defeating members of OTHER clans

  3. Security
    - No RLS changes needed (reputation is clan-level data)
*/

-- Add reputation columns to clans table
ALTER TABLE clans
ADD COLUMN IF NOT EXISTS reputation integer DEFAULT 0,
ADD COLUMN IF NOT EXISTS last_reputation_decay timestamptz DEFAULT now();

-- Create daily reputation decay function
CREATE OR REPLACE FUNCTION decay_clan_reputation(p_clan_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_last_decay timestamptz;
  v_now timestamptz := now();
  v_current_reputation integer;
  v_decay_amount integer;
BEGIN
  SELECT last_reputation_decay, reputation
  INTO v_last_decay, v_current_reputation
  FROM clans
  WHERE id = p_clan_id;

  -- Check if 24 hours have passed
  IF v_now - v_last_decay >= interval '24 hours' THEN
    -- Calculate 1% decay (minimum 1 point if reputation > 0)
    IF v_current_reputation > 0 THEN
      v_decay_amount := GREATEST(1, FLOOR(v_current_reputation * 0.01));

      UPDATE clans
      SET reputation = GREATEST(0, reputation - v_decay_amount),
          last_reputation_decay = v_now
      WHERE id = p_clan_id;

      -- Only log if decay actually happened
      IF v_decay_amount > 0 THEN
        INSERT INTO clan_logs (clan_id, log_type, message)
        VALUES (p_clan_id, 'reputation_decay',
                format('Daily reputation decay: -%s reputation', v_decay_amount));
      END IF;
    ELSE
      -- Just update the timestamp if reputation is already 0
      UPDATE clans
      SET last_reputation_decay = v_now
      WHERE id = p_clan_id;
    END IF;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION decay_clan_reputation(uuid) TO authenticated;

-- Create function to award reputation for PvP victories
CREATE OR REPLACE FUNCTION award_clan_pvp_reputation(
  p_winner_clan_id uuid,
  p_loser_clan_id uuid,
  p_winner_level integer,
  p_loser_level integer
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_reputation_gain integer;
  v_level_bonus integer;
BEGIN
  -- Only award reputation if clans are different
  IF p_winner_clan_id IS NULL OR p_loser_clan_id IS NULL OR p_winner_clan_id = p_loser_clan_id THEN
    RETURN 0;
  END IF;

  -- Base reputation gain
  v_reputation_gain := 10;

  -- Bonus for defeating higher level players (+2 per level)
  v_level_bonus := GREATEST(0, (p_loser_level - p_winner_level) * 2);
  v_reputation_gain := v_reputation_gain + v_level_bonus;

  -- Award reputation to winner's clan
  UPDATE clans
  SET reputation = reputation + v_reputation_gain
  WHERE id = p_winner_clan_id;

  -- Log the reputation gain
  INSERT INTO clan_logs (clan_id, log_type, message)
  SELECT p_winner_clan_id, 'reputation_gain',
         format('Gained %s reputation from PvP victory%s',
                v_reputation_gain,
                CASE WHEN v_level_bonus > 0
                     THEN format(' (includes +%s for defeating higher level player)', v_level_bonus)
                     ELSE ''
                END);

  RETURN v_reputation_gain;
END;
$$;

GRANT EXECUTE ON FUNCTION award_clan_pvp_reputation(uuid, uuid, integer, integer) TO authenticated;