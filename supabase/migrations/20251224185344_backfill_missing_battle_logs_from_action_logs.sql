/*
  # Backfill Missing Battle Logs from Action Logs

  1. Changes
    - Reconstructs missing battle_logs entries from action_logs data
    - Extracts defender information from result_text
    - Calculates battle details from combat breakdown text
    - Fills in 16 missing battles from Dec 24 13:13 to 18:48

  2. Details
    - Uses action_logs with action_type='pvp_attack' that have no corresponding battle_logs
    - Parses result_text to extract defender name, combat stats, and resources stolen
    - Creates complete battle_logs entries with all required fields
*/

-- Backfill missing battle logs from action_logs
INSERT INTO battle_logs (
  attacker_id,
  defender_id,
  attacker_username,
  defender_username,
  winner_id,
  attacker_power,
  defender_power,
  gold_stolen,
  food_stolen,
  wood_stolen,
  stone_stolen,
  battle_seed,
  battle_text,
  created_at
)
SELECT 
  al.player_id as attacker_id,
  p_defender.id as defender_id,
  p_attacker.username as attacker_username,
  p_defender.username as defender_username,
  CASE WHEN al.success THEN al.player_id ELSE p_defender.id END as winner_id,
  
  -- Extract attacker power from result_text
  COALESCE(
    (regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer,
    0
  ) as attacker_power,
  
  -- Extract defender power from result_text
  COALESCE(
    (regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer,
    0
  ) as defender_power,
  
  -- Extract resources from victory text or use 0 for defeats
  CASE WHEN al.success THEN
    COALESCE((regexp_match(al.result_text, '💰 \+(\d+) Gold'))[1]::integer, 0)
  ELSE 0 END as gold_stolen,
  
  CASE WHEN al.success THEN
    COALESCE((regexp_match(al.result_text, '🍖 \+(\d+) Food'))[1]::integer, 0)
  ELSE 0 END as food_stolen,
  
  CASE WHEN al.success THEN
    COALESCE((regexp_match(al.result_text, '🪵 \+(\d+) Wood'))[1]::integer, 0)
  ELSE 0 END as wood_stolen,
  
  CASE WHEN al.success THEN
    COALESCE((regexp_match(al.result_text, '🪨 \+(\d+) Stone'))[1]::integer, 0)
  ELSE 0 END as stone_stolen,
  
  'backfill-' || al.id::text as battle_seed,
  
  -- Create battle text
  CASE WHEN al.success THEN
    FORMAT(
      E'⚔️ %s [Lv.%s] DEFEATED %s [Lv.%s]\n\n💥 Power: %s vs %s\n💰 Plundered: %s gold, %s food, %s wood, %s stone',
      p_attacker.username,
      p_attacker.level,
      p_defender.username,
      p_defender.level,
      COALESCE((regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, '💰 \+(\d+) Gold'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, '🍖 \+(\d+) Food'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, '🪵 \+(\d+) Wood'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, '🪨 \+(\d+) Stone'))[1]::integer, 0)
    )
  ELSE
    FORMAT(
      E'🛡️ %s [Lv.%s] DEFENDED against %s [Lv.%s]\n\n💥 Power: %s vs %s',
      p_defender.username,
      p_defender.level,
      p_attacker.username,
      p_attacker.level,
      COALESCE((regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer, 0),
      COALESCE((regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer, 0)
    )
  END as battle_text,
  
  al.created_at
FROM action_logs al
JOIN players p_attacker ON p_attacker.id = al.player_id
JOIN players p_defender ON p_defender.username = CASE 
  WHEN al.success THEN 
    COALESCE(
      (regexp_match(al.result_text, 'raided ([^\[]+) \['))[1],
      (regexp_match(al.result_text, 'successfully raided ([^\[]+) \['))[1]
    )
  ELSE 
    COALESCE(
      (regexp_match(al.result_text, 'defeated by ([^\[]+) \['))[1],
      (regexp_match(al.result_text, 'were defeated by ([^\[]+) \['))[1]
    )
  END
WHERE al.action_type = 'pvp_attack'
  AND al.created_at > '2025-12-24 13:06:34'::timestamptz
  AND NOT EXISTS (
    SELECT 1 FROM battle_logs bl 
    WHERE bl.attacker_id = al.player_id 
    AND ABS(EXTRACT(EPOCH FROM (bl.created_at - al.created_at))) < 2
  )
ORDER BY al.created_at;