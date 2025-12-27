/*
  # Increase Quest XP Rewards
  
  1. Changes
    - Increase XP rewards for all normal quests by approximately 60-70%
    - Easy quests: Now award ~15-35 XP (was 10-25 XP)
    - Medium quests: Now award ~40-105 XP (was 25-65 XP)
    - Hard quests: Now award ~100-210 XP (was 60-130 XP)
    - Epic quests: Now award ~240-480 XP (was 150-300 XP)
    - Makes questing more rewarding and competitive with other activities
  
  2. Security
    - No RLS changes needed
    - Maintains existing access controls
*/

-- Update Easy difficulty quests (level 1)
UPDATE quests
SET 
  xp_reward_min = FLOOR(xp_reward_min * 1.6),
  xp_reward_max = FLOOR(xp_reward_max * 1.7)
WHERE difficulty = 'easy' AND weight > 0;

-- Update Medium difficulty quests (level 2-4)
UPDATE quests
SET 
  xp_reward_min = FLOOR(xp_reward_min * 1.6),
  xp_reward_max = FLOOR(xp_reward_max * 1.65)
WHERE difficulty = 'medium' AND weight > 0;

-- Update Hard difficulty quests (level 5-7)
UPDATE quests
SET 
  xp_reward_min = FLOOR(xp_reward_min * 1.6),
  xp_reward_max = FLOOR(xp_reward_max * 1.6)
WHERE difficulty = 'hard' AND weight > 0;

-- Update Epic difficulty quests (level 8-10, excluding legendary quests with weight 0)
UPDATE quests
SET 
  xp_reward_min = FLOOR(xp_reward_min * 1.6),
  xp_reward_max = FLOOR(xp_reward_max * 1.6)
WHERE difficulty = 'epic' AND weight > 0;
