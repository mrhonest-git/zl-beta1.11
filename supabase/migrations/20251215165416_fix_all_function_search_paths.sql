/*
  # Fix All Function Search Paths

  1. Security Improvements
    - Set explicit search_path for all functions in public schema
    - Prevents search_path hijacking attacks
    - Ensures functions always use correct schema
  
  2. Approach
    - Dynamically update all functions
    - Sets search_path = public, pg_temp for all
*/

-- Update search_path for all functions in public schema
DO $$
DECLARE
  func_record RECORD;
  alter_stmt TEXT;
BEGIN
  FOR func_record IN 
    SELECT 
      p.oid,
      p.proname as function_name,
      pg_get_function_identity_arguments(p.oid) as arguments
    FROM pg_proc p
    JOIN pg_namespace n ON p.pronamespace = n.oid
    WHERE n.nspname = 'public'
      AND p.prokind = 'f'
  LOOP
    alter_stmt := format(
      'ALTER FUNCTION %s(%s) SET search_path = public, pg_temp',
      func_record.function_name,
      func_record.arguments
    );
    
    BEGIN
      EXECUTE alter_stmt;
      RAISE NOTICE 'Updated: %', func_record.function_name;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Failed to update %: %', func_record.function_name, SQLERRM;
    END;
  END LOOP;
END $$;