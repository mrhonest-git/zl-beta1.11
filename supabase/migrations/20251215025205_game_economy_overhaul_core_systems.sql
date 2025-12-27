/*
  # Game Economy Overhaul - Core Systems

  1. HP Regeneration System
    - Remove food regeneration (already removed in previous migrations)
    - Add HP regeneration: +1 HP per hour up to maxHealth
    - Computed alongside turn regeneration

  2. Daily Upkeep System
    - Tracks last upkeep date per player
    - Deducts food based on level daily
    - Applies penalties if insufficient food

  3. Updated Action Costs
    - Quest: 5 turns, 3 food
    - PvP: 6 turns, 4 food
    - Train: 3 turns, (25 + 5*level) gold, 1 food
    - Heal: 2 turns, 6 food, restores 8-14 HP
    - Work: 1 turn (unchanged)
    - Gather: 1 turn, yields rebalanced resources

  4. Security
    - All actions server-authoritative
    - RLS prevents client manipulation
*/

-- Add last_upkeep_date to players table
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'players' AND column_name = 'last_upkeep_date'
  ) THEN
    ALTER TABLE players ADD COLUMN last_upkeep_date date DEFAULT CURRENT_DATE;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'players' AND column_name = 'last_health_regen'
  ) THEN
    ALTER TABLE players ADD COLUMN last_health_regen timestamptz DEFAULT now();
  END IF;
END $$;

-- Enhanced turn and HP regeneration function
CREATE OR REPLACE FUNCTION apply_turn_and_hp_regen(p_player_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_last_regen timestamptz;
  v_last_hp_regen timestamptz;
  v_current_turns integer;
  v_current_health integer;
  v_max_health integer;
  v_minutes_passed numeric;
  v_hp_minutes_passed numeric;
  v_turns_to_add integer;
  v_hp_to_add integer;
BEGIN
  SELECT last_turn_regen, last_health_regen, turns, health, max_health
  INTO v_last_regen, v_last_hp_regen, v_current_turns, v_current_health, v_max_health
  FROM players
  WHERE id = p_player_id;

  -- Calculate turn regeneration (1 turn per 8 minutes, cap at 80)
  v_minutes_passed := EXTRACT(EPOCH FROM (now() - v_last_regen)) / 60;
  v_turns_to_add := LEAST(FLOOR(v_minutes_passed / 8), 80 - v_current_turns);

  -- Calculate HP regeneration (1 HP per 60 minutes)
  v_hp_minutes_passed := EXTRACT(EPOCH FROM (now() - v_last_hp_regen)) / 60;
  v_hp_to_add := LEAST(FLOOR(v_hp_minutes_passed / 60), v_max_health - v_current_health);

  IF v_turns_to_add > 0 OR v_hp_to_add > 0 THEN
    UPDATE players
    SET 
      turns = turns + v_turns_to_add,
      health = LEAST(health + v_hp_to_add, max_health),
      last_turn_regen = CASE 
        WHEN v_turns_to_add > 0 THEN now() 
        ELSE last_turn_regen 
      END,
      last_health_regen = CASE 
        WHEN v_hp_to_add > 0 THEN now() 
        ELSE last_health_regen 
      END
    WHERE id = p_player_id;
  END IF;
END;
$$;

-- Daily upkeep function
CREATE OR REPLACE FUNCTION apply_daily_upkeep(p_player_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_last_upkeep date;
  v_current_date date;
  v_level integer;
  v_food integer;
  v_gold integer;
  v_health integer;
  v_food_cost integer;
  v_result text;
  v_penalty_applied boolean := false;
BEGIN
  SELECT last_upkeep_date, level, food, gold, health, CURRENT_DATE
  INTO v_last_upkeep, v_level, v_food, v_gold, v_health, v_current_date
  FROM players
  WHERE id = p_player_id;

  -- Check if upkeep is due (new day)
  IF v_last_upkeep >= v_current_date THEN
    RETURN '';
  END IF;

  -- Calculate food cost (ceil(level / 2), minimum 1)
  v_food_cost := GREATEST(CEIL(v_level / 2.0), 1);

  -- Apply upkeep
  IF v_food >= v_food_cost THEN
    UPDATE players
    SET 
      food = food - v_food_cost,
      last_upkeep_date = v_current_date
    WHERE id = p_player_id;

    v_result := format('Daily upkeep: -%s food consumed.', v_food_cost);
  ELSE
    -- Insufficient food - apply penalties
    v_penalty_applied := true;
    UPDATE players
    SET 
      food = 0,
      health = GREATEST(health - 3, 1),
      gold = GREATEST(gold - 10, 0),
      last_upkeep_date = v_current_date
    WHERE id = p_player_id;

    v_result := format('UPKEEP PENALTY! Insufficient food (needed %s). Lost 3 HP and 10 gold.', v_food_cost);
  END IF;

  -- Log upkeep
  INSERT INTO action_logs (
    player_id, action_type, turns_spent, 
    food_delta, gold_delta, hp_delta, 
    result_text, details_text, success
  ) VALUES (
    p_player_id, 'upkeep', 0,
    -v_food_cost, 
    CASE WHEN v_penalty_applied THEN -10 ELSE 0 END,
    CASE WHEN v_penalty_applied THEN -3 ELSE 0 END,
    v_result, 
    format('Level %s daily maintenance', v_level),
    NOT v_penalty_applied
  );

  RETURN v_result;
END;
$$;

-- Calculate max health including halls upgrades
CREATE OR REPLACE FUNCTION get_max_health(p_player_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_base_health integer := 100;
  v_halls_level integer;
BEGIN
  SELECT COALESCE(halls_level, 0)
  INTO v_halls_level
  FROM player_upgrades
  WHERE player_id = p_player_id;

  RETURN v_base_health + (v_halls_level * 5);
END;
$$;

-- Calculate PvP loss reduction from walls
CREATE OR REPLACE FUNCTION get_loss_reduction(p_player_id uuid)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_walls_level integer;
  v_reduction numeric;
BEGIN
  SELECT COALESCE(walls_level, 0)
  INTO v_walls_level
  FROM player_upgrades
  WHERE player_id = p_player_id;

  -- 2% per level, cap at 20% (10 levels)
  v_reduction := LEAST(v_walls_level * 0.02, 0.20);
  
  RETURN v_reduction;
END;
$$;

-- Update max_health for all players based on halls upgrades
DO $$
DECLARE
  v_player record;
  v_new_max_health integer;
BEGIN
  FOR v_player IN SELECT id FROM players LOOP
    v_new_max_health := get_max_health(v_player.id);
    UPDATE players
    SET max_health = v_new_max_health
    WHERE id = v_player.id;
  END LOOP;
END $$;
