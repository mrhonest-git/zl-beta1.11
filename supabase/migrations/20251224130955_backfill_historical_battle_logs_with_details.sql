/*
  # Backfill Historical Battle Logs with Full Details
  
  1. Purpose
    - Populate battle_logs table with all historical PvP battles from action_logs
    - Extract combat details from result_text including power values and loot
    - Ensures all past battles are visible in player battle logs
  
  2. Process
    - Extract attacker and defender information from action_logs where action_type = 'pvp_attack'
    - Parse defender username, combat stats, and loot from result_text
    - Lookup defender player_id from username
    - Determine winner based on success field
    - Extract attack/defense power values using regex
    - Insert entries into battle_logs only if they don't already exist
  
  3. Data Extraction
    - Attacker Power: Extracted from "Your Attack Power: X"
    - Defender Power: Extracted from "Their Defense Power: X"
    - Gold/Food/Wood/Stone: Extracted from spoils section
    - Battle Text: Full result_text preserved
    - Battle Seed: Generated as 'historical_' + action_id
*/

-- Backfill battle logs from historical PvP actions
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
SELECT DISTINCT
  al.player_id as attacker_id,
  defender.id as defender_id,
  attacker.username as attacker_username,
  defender.username as defender_username,
  CASE 
    WHEN al.success THEN al.player_id
    ELSE defender.id
  END as winner_id,
  -- Extract attacker power from "Your Attack Power: X"
  COALESCE(
    (regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer,
    0
  ) as attacker_power,
  -- Extract defender power from "Their Defense Power: X"
  COALESCE(
    (regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer,
    0
  ) as defender_power,
  -- Extract gold from "+X Gold"
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Gold'))[1]::integer,
    0
  ) as gold_stolen,
  -- Extract food from "+X Food"
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Food'))[1]::integer,
    0
  ) as food_stolen,
  -- Extract wood from "+X Wood"
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Wood'))[1]::integer,
    0
  ) as wood_stolen,
  -- Extract stone from "+X Stone"
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Stone'))[1]::integer,
    0
  ) as stone_stolen,
  'historical_' || al.id::text as battle_seed,
  al.result_text as battle_text,
  al.created_at
FROM action_logs al
JOIN players attacker ON attacker.id = al.player_id
JOIN players defender ON defender.username = SUBSTRING(al.result_text FROM 'raided ([^ ]+) \[Lv\.')
WHERE al.action_type = 'pvp_attack'
  AND SUBSTRING(al.result_text FROM 'raided ([^ ]+) \[Lv\.') IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM battle_logs bl
    WHERE bl.attacker_id = al.player_id
      AND bl.created_at = al.created_at
  )
ON CONFLICT DO NOTHING;
