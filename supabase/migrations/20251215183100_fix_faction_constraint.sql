/*
  # Fix Faction Constraint
  
  Updates the faction check constraint to match the UI options:
  - Zeus (God of the Sky)
  - Athena (Goddess of Wisdom)
  - Ares (God of War)
  - Hermes (God of Speed)
  
  This replaces 'Hades' and 'Poseidon' with 'Ares' and 'Hermes' to match the signup form.
*/

-- Drop the old constraint
ALTER TABLE players DROP CONSTRAINT IF EXISTS players_faction_check;

-- Add the new constraint with correct faction values
ALTER TABLE players ADD CONSTRAINT players_faction_check 
CHECK (faction = ANY (ARRAY['Zeus'::text, 'Athena'::text, 'Ares'::text, 'Hermes'::text]));