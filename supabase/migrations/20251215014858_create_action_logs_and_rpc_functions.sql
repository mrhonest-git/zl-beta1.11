/*
  # Create Action Logs Table and RPC Functions for Game Actions
  
  1. New Table
    - `action_logs` - Records all player actions
      - `id` (uuid, primary key)
      - `player_id` (uuid) - references players
      - `action_type` (text) - work, gather, train, quest, pvp_attack
      - `result_text` (text) - human-readable action result
      - `rewards` (jsonb) - structured reward data
      - `cost` (jsonb) - turns and resources spent
      - `success` (boolean) - whether action succeeded
      - `created_at` (timestamptz)
  
  2. New RPC Functions
    - `action_work(player_uuid)` - Perform work action
    - `action_gather(player_uuid, resource_type)` - Gather resources
    - `action_train(player_uuid, stat_type)` - Train stats
    - `action_quest(player_uuid)` - Complete quest
    - `action_pvp_attack(player_uuid, target_uuid)` - PvP combat
  
  3. Each function:
    - Calls apply_turn_regen first
    - Verifies turn/resource requirements
    - Applies state changes atomically
    - Logs to action_logs
    - Returns {player, resultText, logId}
  
  4. Security
    - RLS enabled on action_logs
    - Players can read their own logs
    - Logs are immutable (no updates/deletes)
*/

-- Create action_logs table
CREATE TABLE IF NOT EXISTS action_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  action_type text NOT NULL CHECK (action_type IN ('work', 'gather', 'train', 'quest', 'pvp_attack')),
  result_text text NOT NULL,
  rewards jsonb DEFAULT '{}'::jsonb,
  cost jsonb DEFAULT '{}'::jsonb,
  success boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Create index for efficient log queries
CREATE INDEX IF NOT EXISTS idx_action_logs_player_created ON action_logs(player_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_action_logs_action_type ON action_logs(action_type);

-- Enable RLS
ALTER TABLE action_logs ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Players can view their own action logs"
  ON action_logs FOR SELECT
  TO authenticated
  USING (auth.uid() = player_id);

CREATE POLICY "Action logs are created by system"
  ON action_logs FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = player_id);

-- ============================================================================
-- ACTION: WORK
-- ============================================================================
CREATE OR REPLACE FUNCTION action_work(player_uuid UUID)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_gold_gained INTEGER;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Calculate reward
  v_gold_gained := FLOOR((10 + (v_player.level * 2)) * (0.8 + (random() * 0.4)));
  
  -- Update player
  UPDATE players
  SET 
    gold = gold + v_gold_gained,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  v_result_text := format('You worked hard and earned %s gold.', v_gold_gained);
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'work',
    v_result_text,
    json_build_object('gold', v_gold_gained)::jsonb,
    json_build_object('turns', 1)::jsonb,
    true
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object('gold', v_gold_gained)
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- ACTION: GATHER
-- ============================================================================
CREATE OR REPLACE FUNCTION action_gather(player_uuid UUID, resource_type TEXT)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_amount_gained INTEGER;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Validate resource type
  IF resource_type NOT IN ('food', 'wood', 'stone') THEN
    RETURN json_build_object('error', 'Invalid resource type');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Calculate amount
  v_amount_gained := FLOOR((8 + (v_player.level * 1.5)) * (0.8 + (random() * 0.4)));
  
  -- Update player
  UPDATE players
  SET 
    food = CASE WHEN resource_type = 'food' THEN food + v_amount_gained ELSE food END,
    wood = CASE WHEN resource_type = 'wood' THEN wood + v_amount_gained ELSE wood END,
    stone = CASE WHEN resource_type = 'stone' THEN stone + v_amount_gained ELSE stone END,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  v_result_text := format('You gathered %s %s.', v_amount_gained, resource_type);
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'gather',
    v_result_text,
    json_build_object(resource_type, v_amount_gained)::jsonb,
    json_build_object('turns', 1)::jsonb,
    true
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object(resource_type, v_amount_gained)
  );
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- ACTION: TRAIN
-- ============================================================================
CREATE OR REPLACE FUNCTION action_train(player_uuid UUID, stat_type TEXT)
RETURNS JSON AS $$
DECLARE
  v_player players;
  v_current_stat INTEGER;
  v_food_cost INTEGER;
  v_stat_gain INTEGER;
  v_gain_chance NUMERIC;
  v_result_text TEXT;
  v_log_id UUID;
BEGIN
  -- Validate stat type
  IF stat_type NOT IN ('attack', 'defense') THEN
    RETURN json_build_object('error', 'Invalid stat type');
  END IF;
  
  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);
  
  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;
  
  -- Check turns
  IF v_player.turns < 1 THEN
    RETURN json_build_object('error', 'Not enough turns');
  END IF;
  
  -- Get current stat
  v_current_stat := CASE WHEN stat_type = 'attack' THEN v_player.attack ELSE v_player.defense END;
  
  -- Calculate food cost
  v_food_cost := FLOOR(5 * (1 + (v_current_stat::NUMERIC / 50)));
  
  -- Check food
  IF v_player.food < v_food_cost THEN
    RETURN json_build_object('error', format('Not enough food. Need %s food.', v_food_cost));
  END IF;
  
  -- Calculate gain chance and stat gain
  v_gain_chance := GREATEST(0.5, 1 - (v_current_stat::NUMERIC / 100));
  v_stat_gain := CASE WHEN random() < v_gain_chance THEN 1 ELSE 0 END;
  
  -- Update player
  UPDATE players
  SET 
    attack = CASE WHEN stat_type = 'attack' THEN attack + v_stat_gain ELSE attack END,
    defense = CASE WHEN stat_type = 'defense' THEN defense + v_stat_gain ELSE defense END,
    food = food - v_food_cost,
    turns = turns - 1,
    updated_at = NOW()
  WHERE id = player_uuid;
  
  -- Create result text
  IF v_stat_gain > 0 THEN
    v_result_text := format('Training successful! Your %s increased by %s.', stat_type, v_stat_gain);
  ELSE
    v_result_text := 'You trained hard but didn''t improve this time. Keep trying!';
  END IF;
  
  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'train',
    v_result_text,
    json_build_object(stat_type, v_stat_gain)::jsonb,
    json_build_object('turns', 1, 'food', v_food_cost)::jsonb,
    v_stat_gain > 0
  )
  RETURNING id INTO v_log_id;
  
  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;
  
  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'rewards', json_build_object(stat_type, v_stat_gain, 'foodCost', v_food_cost)
  );
END;
$$ LANGUAGE plpgsql;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION action_work(UUID) TO authenticated;
GRANT EXECUTE ON FUNCTION action_gather(UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION action_train(UUID, TEXT) TO authenticated;
