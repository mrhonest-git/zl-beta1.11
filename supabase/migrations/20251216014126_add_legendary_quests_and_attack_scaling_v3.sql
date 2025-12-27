/*
  # Add Legendary Quests and Attack-Based Success Scaling

  1. New Features
    - Legendary Quests: 0.05% chance to trigger ultra-rare quests with 3-5x rewards
    - Attack Scaling: Player attack vs average attack influences success rate
    - Dynamic Success Rate: Base 75-85% ± up to 10% based on attack stats (capped 60-95%)
  
  2. New Tables
    - None (uses existing quests table)
  
  3. Changes to Functions
    - action_quest: Updated to include attack-based success calculation and legendary quest rolls
  
  4. Quest Balance
    - Higher attack = better success rate (up to +10% bonus)
    - Lower attack = worse success rate (up to -10% penalty)
    - Legendary quests provide 3-5x normal rewards
    - Success rate capped between 60% and 95% for fairness
    - Legendary quests marked as "epic" difficulty with weight 0 (not in normal rotation)
  
  5. Security
    - No RLS changes needed
    - Maintains existing access controls
*/

-- Add legendary quests to the quests table (using "epic" difficulty, weight 0 for exclusion from normal rotation)
INSERT INTO quests (name, description, difficulty, success_text, failure_text, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight)
VALUES 
  (
    '⚡ THE TRIAL OF OLYMPUS',
    'The gods themselves have summoned you to Olympus for a test of valor that will echo through eternity. Only the mightiest heroes dare accept this divine challenge.',
    'epic',
    'Zeus himself nods in approval as you complete the impossible trial. The heavens shake with thunderous applause, and you are forever marked as a champion of Olympus.',
    'Even the greatest heroes sometimes fall short of divine expectations. The gods watch with disappointment as you struggle, though they acknowledge your courage.',
    1,
    500,
    800,
    600,
    1000,
    0
  ),
  (
    '🏛️ THE FORGOTTEN TITAN',
    'Deep beneath the earth, an ancient Titan stirs from its millennia-long slumber. The fate of the world rests on your shoulders as you venture into the depths.',
    'epic',
    'Your blade strikes true, and the Titan falls back into eternal sleep. Legends will be sung of this day for centuries to come, and treasures beyond imagination are yours.',
    'The Titan''s power proves overwhelming. You barely escape with your life, humbled by forces that existed before the gods themselves.',
    5,
    800,
    1200,
    1000,
    1800,
    0
  ),
  (
    '👑 THE CROWN OF DESTINY',
    'A prophecy foretold that one hero would claim the legendary Crown of Destiny, an artifact that grants wisdom beyond mortal comprehension. Today, that prophecy speaks your name.',
    'epic',
    'The Crown accepts you as its bearer! Ancient knowledge floods your mind, and you feel the weight of destiny settling upon your shoulders. You are forever changed.',
    'The Crown rejects your touch, deeming you not yet ready for such power. Perhaps destiny has other plans, or perhaps you must grow stronger still.',
    8,
    1000,
    1500,
    1500,
    2500,
    0
  ),
  (
    '🌟 THE COSMIC CONVERGENCE',
    'The stars align in a pattern seen only once every thousand years. Reality itself bends, and you find yourself face-to-face with the fundamental forces of creation.',
    'epic',
    'You harness the cosmic power and reshape reality in your favor! The universe itself acknowledges your mastery, granting you power beyond mortal limits.',
    'The cosmic forces prove too chaotic to control. You are flung back to your world, mind reeling from glimpses of infinite possibilities.',
    10,
    1500,
    2000,
    2000,
    3500,
    0
  );

-- Update action_quest function to include attack scaling and legendary quest rolls
CREATE OR REPLACE FUNCTION action_quest(player_uuid UUID)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_player players;
  v_quest quests;
  v_total_weight INTEGER;
  v_random_value NUMERIC;
  v_is_success BOOLEAN;
  v_success_rate NUMERIC;
  v_base_success_rate NUMERIC;
  v_attack_modifier NUMERIC;
  v_avg_attack NUMERIC;
  v_xp_gained INTEGER := 0;
  v_gold_gained INTEGER := 0;
  v_health_lost INTEGER := 0;
  v_result_text TEXT;
  v_level_up_result JSON;
  v_new_level INTEGER;
  v_new_xp INTEGER;
  v_levels_gained INTEGER;
  v_log_id UUID;
  v_final_health INTEGER;
  v_health_result record;
  v_is_legendary BOOLEAN := FALSE;
  v_legendary_multiplier NUMERIC;
BEGIN
  -- Apply health regen/revival
  SELECT * INTO v_health_result FROM apply_health_regen_and_revival(player_uuid);

  -- Apply turn regeneration
  SELECT * INTO v_player FROM apply_turn_regen(player_uuid);

  IF v_player IS NULL THEN
    RETURN json_build_object('error', 'Player not found');
  END IF;

  -- Apply health regeneration (legacy)
  SELECT * INTO v_player FROM apply_health_regen(player_uuid);

  -- BLOCK if incapacitated
  IF v_player.is_incapacitated THEN
    RETURN json_build_object('error', format('You are incapacitated and must rest. You will recover at %s.', 
      TO_CHAR(v_player.incapacitated_until, 'YYYY-MM-DD HH24:MI:SS')));
  END IF;

  -- Check turns
  IF v_player.turns < 5 THEN
    RETURN json_build_object('error', 'Not enough turns. Quests require 5 turns.');
  END IF;

  -- Check for legendary quest roll (0.05% chance = 0.0005)
  IF random() < 0.0005 THEN
    v_is_legendary := TRUE;
    v_legendary_multiplier := 3.0 + (random() * 2.0); -- 3-5x multiplier
    
    -- Select a legendary quest (weight = 0)
    SELECT * INTO v_quest
    FROM quests
    WHERE min_level <= v_player.level AND weight = 0
    ORDER BY random()
    LIMIT 1;
    
    -- If no legendary quest found, fall through to normal quests
    IF v_quest IS NULL THEN
      v_is_legendary := FALSE;
    END IF;
  END IF;

  -- If not legendary, select normal quest
  IF NOT v_is_legendary THEN
    -- Get available quests (exclude legendary ones with weight = 0)
    SELECT SUM(weight) INTO v_total_weight
    FROM quests
    WHERE min_level <= v_player.level AND weight > 0;

    IF v_total_weight IS NULL OR v_total_weight = 0 THEN
      RETURN json_build_object('error', 'No available quests');
    END IF;

    -- Weighted random selection
    v_random_value := random() * v_total_weight;

    SELECT * INTO v_quest
    FROM (
      SELECT *, SUM(weight) OVER (ORDER BY id) as cumulative_weight
      FROM quests
      WHERE min_level <= v_player.level AND weight > 0
    ) q
    WHERE cumulative_weight >= v_random_value
    ORDER BY cumulative_weight
    LIMIT 1;
  END IF;

  -- Calculate average attack across all players
  SELECT AVG(attack) INTO v_avg_attack FROM players;
  
  -- Calculate attack modifier (-10% to +10% based on player vs average)
  -- If player attack is 50% higher than average, get +10% bonus
  -- If player attack is 50% lower than average, get -10% penalty
  v_attack_modifier := 0;
  IF v_avg_attack > 0 THEN
    v_attack_modifier := LEAST(0.10, GREATEST(-0.10, (v_player.attack - v_avg_attack) / v_avg_attack * 0.2));
  END IF;

  -- Base success rate (75-85%)
  v_base_success_rate := 0.75 + (random() * 0.10);
  
  -- Apply attack modifier and cap between 60% and 95%
  v_success_rate := LEAST(0.95, GREATEST(0.60, v_base_success_rate + v_attack_modifier));
  
  -- Legendary quests have slightly better success rate (+5%)
  IF v_is_legendary THEN
    v_success_rate := LEAST(0.95, v_success_rate + 0.05);
  END IF;

  -- Determine success
  v_is_success := random() < v_success_rate;

  IF v_is_success THEN
    -- SUCCESS
    v_xp_gained := FLOOR(v_quest.xp_reward_min + (random() * (v_quest.xp_reward_max - v_quest.xp_reward_min)));
    v_gold_gained := FLOOR(v_quest.gold_reward_min + (random() * (v_quest.gold_reward_max - v_quest.gold_reward_min)));
    
    -- Apply legendary multiplier
    IF v_is_legendary THEN
      v_xp_gained := FLOOR(v_xp_gained * v_legendary_multiplier);
      v_gold_gained := FLOOR(v_gold_gained * v_legendary_multiplier);
    END IF;
    
    -- Narrative success format
    IF v_is_legendary THEN
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n✨ LEGENDARY QUEST ✨\n%s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n🌟 %s\n\n💎 LEGENDARY REWARDS:\n   • %s XP (%.1fx multiplier!)\n   • %s Gold (%.1fx multiplier!)', 
        v_quest.name, 
        v_quest.description, 
        v_quest.success_text, 
        v_xp_gained,
        v_legendary_multiplier,
        v_gold_gained,
        v_legendary_multiplier
      );
    ELSE
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n📜 %s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n✨ %s\n\n💰 Rewards Earned:\n   • %s XP\n   • %s Gold', 
        v_quest.name, 
        v_quest.description, 
        v_quest.success_text, 
        v_xp_gained, 
        v_gold_gained
      );
    END IF;
  ELSE
    -- FAILURE - narrative, not clinical
    v_health_lost := FLOOR(1 + (random() * 3))::INTEGER;
    
    -- Legendary quest failures hurt more
    IF v_is_legendary THEN
      v_health_lost := v_health_lost * 2;
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n⚡ LEGENDARY QUEST ⚡\n%s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n💔 %s\n\nThe legendary challenge proves too much. You stagger away, having lost %s health in the brutal ordeal.', 
        v_quest.name,
        v_quest.description,
        v_quest.failure_text,
        v_health_lost
      );
    ELSE
      v_result_text := format(
        E'━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n📜 %s\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n%s\n\n💔 %s\n\nYou nurse your wounds, having lost %s health in the ordeal.', 
        v_quest.name,
        v_quest.description,
        v_quest.failure_text,
        v_health_lost
      );
    END IF;
  END IF;

  -- Calculate level up
  v_level_up_result := calculate_level_up(v_player.xp + v_xp_gained, v_player.level);
  v_new_level := (v_level_up_result->>'level')::INTEGER;
  v_new_xp := (v_level_up_result->>'xp')::INTEGER;
  v_levels_gained := v_new_level - v_player.level;

  IF v_levels_gained > 0 THEN
    v_result_text := v_result_text || format(E'\n\n🎉 LEVEL UP! You are now level %s!', v_new_level);
  END IF;

  -- Calculate final health (can go to 0)
  v_final_health := GREATEST(0, v_player.health - v_health_lost);

  -- Update player (health can reach 0)
  UPDATE players
  SET 
    xp = v_new_xp,
    level = v_new_level,
    gold = gold + v_gold_gained,
    health = v_final_health,
    max_health = CASE WHEN v_levels_gained > 0 THEN max_health + (v_levels_gained * 10) ELSE max_health END,
    attack = CASE WHEN v_levels_gained > 0 THEN attack + v_levels_gained ELSE attack END,
    defense = CASE WHEN v_levels_gained > 0 THEN defense + v_levels_gained ELSE defense END,
    turns = turns - 5,
    updated_at = NOW()
  WHERE id = player_uuid;

  -- Check for incapacitation (health reaches 0)
  IF v_final_health = 0 THEN
    PERFORM trigger_incapacitation(
      player_uuid,
      format('%s has been incapacitated during a perilous quest. They lie wounded and require time to recover.', v_player.username)
    );

    v_result_text := v_result_text || format(
      E'\n\n⚠️ INCAPACITATED\nYour injuries are too severe. You slip into unconsciousness and will need time to recover.\nRecovery time: %s', 
      TO_CHAR(now() + INTERVAL '6 hours', 'YYYY-MM-DD HH24:MI:SS')
    );
  END IF;

  -- Log action
  INSERT INTO action_logs (player_id, action_type, result_text, rewards, cost, success)
  VALUES (
    player_uuid,
    'quest',
    v_result_text,
    json_build_object('xp', v_xp_gained, 'gold', v_gold_gained, 'levelsGained', v_levels_gained, 'legendary', v_is_legendary)::jsonb,
    json_build_object('turns', 5, 'health', v_health_lost)::jsonb,
    v_is_success
  )
  RETURNING id INTO v_log_id;

  -- Get updated player
  SELECT * INTO v_player FROM players WHERE id = player_uuid;

  RETURN json_build_object(
    'success', true,
    'player', row_to_json(v_player),
    'resultText', v_result_text,
    'logId', v_log_id,
    'quest', json_build_object(
      'name', v_quest.name,
      'success', v_is_success,
      'xp', v_xp_gained,
      'gold', v_gold_gained,
      'healthLost', v_health_lost,
      'incapacitated', v_final_health = 0,
      'levelUp', v_levels_gained > 0,
      'newLevel', v_new_level,
      'legendary', v_is_legendary,
      'successRate', ROUND(v_success_rate * 100, 1),
      'attackModifier', ROUND(v_attack_modifier * 100, 1)
    )
  );
END;
$$;

GRANT EXECUTE ON FUNCTION action_quest(uuid) TO authenticated;