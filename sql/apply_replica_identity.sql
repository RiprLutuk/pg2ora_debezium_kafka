-- ===================================================================================
-- AUTOMATION: APPLY REPLICA IDENTITY FULL
-- ===================================================================================
-- Executed by setup-and-run.sh
-- ===================================================================================

DO $$
DECLARE
    -- Variables injected by shell script (sed) or defaults
    target_schema TEXT := :'target_schema'; 
    excluded_tables TEXT[] := :'excluded_tables'::TEXT[];
    
    included_tables TEXT[] := :'included_tables'::TEXT[];
    
    rec RECORD;
BEGIN
    RAISE NOTICE 'Applying REPLICA IDENTITY FULL for schema: %', target_schema;
    
    FOR rec IN 
        SELECT table_name 
        FROM information_schema.tables 
        WHERE table_schema = target_schema 
          AND table_type = 'BASE TABLE'
          -- Fix: Compare full schema.table name
          AND NOT ((table_schema || '.' || table_name) = ANY(excluded_tables))
          -- New: Handle Whitelist (Include List)
          AND (cardinality(included_tables) = 0 OR (table_schema || '.' || table_name) = ANY(included_tables))
    LOOP
        EXECUTE format('ALTER TABLE %I.%I REPLICA IDENTITY FULL;', target_schema, rec.table_name);
        RAISE NOTICE 'Updated table: %', rec.table_name;
    END LOOP;
END $$;
