-- ===================================================================================
-- HELPER: FIX TABLE OWNERSHIP
-- ===================================================================================
-- Generates and executes ALTER TABLE ... OWNER TO ... for all tables in schema
-- WARNING: Only works if the current user has superuser privileges or is the owner
-- ===================================================================================

DO $$
DECLARE
    target_schema TEXT := :'target_schema';
    new_owner TEXT := :'new_owner';
    rec RECORD;
BEGIN
    RAISE NOTICE 'Changing ownership of all tables in schema % to %', target_schema, new_owner;

    FOR rec IN 
        SELECT table_name 
        FROM information_schema.tables 
        WHERE table_schema = target_schema 
          AND table_type = 'BASE TABLE'
    LOOP
        BEGIN
            EXECUTE format('ALTER TABLE %I.%I OWNER TO %I;', target_schema, rec.table_name, new_owner);
            RAISE NOTICE 'Changed owner of %', rec.table_name;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Failed to change owner of %: %', rec.table_name, SQLERRM;
        END;
    END LOOP;
END $$;
