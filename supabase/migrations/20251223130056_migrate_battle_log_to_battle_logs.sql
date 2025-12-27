/*
  # Migrate Battle Log Data to Battle Logs Table

  1. Changes
    - Copy all data from battle_log (singular) to battle_logs (plural)
    - Parse battle_text to extract power values and resources
    - Generate placeholder battle_seed values
    - Map attacker_won to winner_id
*/

-- Insert all old battle_log data into battle_logs
INSERT INTO battle_logs (
  id,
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
  bl.id,
  bl.attacker_id,
  bl.defender_id,
  p1.username,
  p2.username,
  -- winner_id is attacker if attacker_won, otherwise defender
  CASE WHEN bl.attacker_won THEN bl.attacker_id ELSE bl.defender_id END,
  -- Extract attacker power from "Power: X vs Y"
  COALESCE(
    (regexp_match(bl.battle_text, 'Power: (\d+) vs'))[1]::integer,
    0
  ),
  -- Extract defender power from "Power: X vs Y"
  COALESCE(
    (regexp_match(bl.battle_text, 'Power: \d+ vs (\d+)'))[1]::integer,
    0
  ),
  -- Extract gold from "Plundered: X gold"
  COALESCE(
    (regexp_match(bl.battle_text, 'Plundered: (\d+) gold'))[1]::integer,
    0
  ),
  -- Extract food from "X food"
  COALESCE(
    (regexp_match(bl.battle_text, '(\d+) food'))[1]::integer,
    0
  ),
  -- Extract wood from "X wood"
  COALESCE(
    (regexp_match(bl.battle_text, '(\d+) wood'))[1]::integer,
    0
  ),
  -- Extract stone from "X stone"
  COALESCE(
    (regexp_match(bl.battle_text, '(\d+) stone'))[1]::integer,
    0
  ),
  -- Generate a placeholder battle_seed
  'legacy-' || bl.id::text,
  bl.battle_text,
  bl.created_at
FROM battle_log bl
LEFT JOIN players p1 ON bl.attacker_id = p1.id
LEFT JOIN players p2 ON bl.defender_id = p2.id
ON CONFLICT (id) DO NOTHING;