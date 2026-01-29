-- ===================================================================================
-- AUTOMATION: FETCH MESSAGE KEY CONFIG
-- ===================================================================================
-- Executed by setup-and-run.sh
-- Output: The MESSAGE_KEY_COLUMNS string only
-- ===================================================================================

DO $$
DECLARE
    target_schema TEXT := :'target_schema';
    excluded_tables TEXT[] := :'excluded_tables'::TEXT[];
    
    included_tables TEXT[] := :'included_tables'::TEXT[];
    
    rec RECORD;
    key_config TEXT := '';
    col_list TEXT;
BEGIN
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
        -- Get all columns
        SELECT string_agg(column_name, ',') INTO col_list
        FROM information_schema.columns
        WHERE table_schema = target_schema AND table_name = rec.table_name;

        IF key_config <> '' THEN
            key_config := key_config || ';';
        END IF;
        
        -- Format: schema.table:col1,col2
        key_config := key_config || format('%s.%s:%s', target_schema, rec.table_name, col_list);
    END LOOP;

    -- Hack to output the result so shell can capture it (printing to stdout via RAISE won't work easily with psql -t)
    -- We will create a temp table and select from it, so psql can capture the output.
    CREATE TEMP TABLE temp_output AS SELECT key_config AS config;
END $$;

SELECT config FROM temp_output;
