/*
  # Backfill New Format Battle Logs
  
  1. Purpose
    - Populate battle_logs for newer PvP battles that use "defeated" and "repelled" language
    - Previous migration only caught older "raided" format
  
  2. Process
    - Extract battles with "You defeated X" (victories)
    - Extract battles with "You were repelled by X" (defeats)
    - Parse combat stats and loot from result_text
    - Insert entries into battle_logs only if they don't already exist
  
  3. Text Formats Handled
    - Victory: "You defeated [username] [Lv.X]"
    - Defeat: "You were repelled by [username] [Lv.X]"
*/

-- Backfill battle logs for "defeated" format (victories)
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
  COALESCE(
    (regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer,
    0
  ) as attacker_power,
  COALESCE(
    (regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer,
    0
  ) as defender_power,
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Gold'))[1]::integer,
    0
  ) as gold_stolen,
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Food'))[1]::integer,
    0
  ) as food_stolen,
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Wood'))[1]::integer,
    0
  ) as wood_stolen,
  COALESCE(
    (regexp_match(al.result_text, '\+(\d+) Stone'))[1]::integer,
    0
  ) as stone_stolen,
  'historical_' || al.id::text as battle_seed,
  al.result_text as battle_text,
  al.created_at
FROM action_logs al
JOIN players attacker ON attacker.id = al.player_id
JOIN players defender ON defender.username = SUBSTRING(al.result_text FROM 'defeated ([^ ]+) \[Lv\.')
WHERE al.action_type = 'pvp_attack'
  AND al.result_text LIKE '%You defeated%'
  AND SUBSTRING(al.result_text FROM 'defeated ([^ ]+) \[Lv\.') IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM battle_logs bl
    WHERE bl.attacker_id = al.player_id
      AND bl.created_at = al.created_at
  )
ON CONFLICT DO NOTHING;

-- Backfill battle logs for "repelled" format (defeats)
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
  defender.id as winner_id,
  COALESCE(
    (regexp_match(al.result_text, 'Your Attack Power: (\d+)'))[1]::integer,
    0
  ) as attacker_power,
  COALESCE(
    (regexp_match(al.result_text, 'Their Defense Power: (\d+)'))[1]::integer,
    0
  ) as defender_power,
  0 as gold_stolen,
  0 as food_stolen,
  0 as wood_stolen,
  0 as stone_stolen,
  'historical_' || al.id::text as battle_seed,
  al.result_text as battle_text,
  al.created_at
FROM action_logs al
JOIN players attacker ON attacker.id = al.player_id
JOIN players defender ON defender.username = SUBSTRING(al.result_text FROM 'repelled by ([^ ]+) \[Lv\.')
WHERE al.action_type = 'pvp_attack'
  AND al.result_text LIKE '%You were repelled%'
  AND SUBSTRING(al.result_text FROM 'repelled by ([^ ]+) \[Lv\.') IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM battle_logs bl
    WHERE bl.attacker_id = al.player_id
      AND bl.created_at = al.created_at
  )
ON CONFLICT DO NOTHING;
