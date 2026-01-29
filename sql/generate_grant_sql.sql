-- ===================================================================================
-- SQL GENERATOR: GRANT PRIVILEGES (No Ownership Change)
-- ===================================================================================
-- This is safer than changing ownership. It allows the sync user to READ data.
-- Run the output of this script as Superuser or the Schema Owner.
-- ===================================================================================

DO $$
DECLARE
    target_schema TEXT := 'public';
    sync_user     TEXT := 'your_sync_user'; -- e.g. holdco_user_itbaoss
BEGIN
    RAISE NOTICE '----------------------------------------------------------------';
    RAISE NOTICE '-- COMMANDS TO GRANT ACCESS TO %', sync_user;
    RAISE NOTICE '----------------------------------------------------------------';

    -- 1. Grant Usage on Schema
    RAISE NOTICE 'GRANT USAGE ON SCHEMA % TO %;', target_schema, sync_user;

    -- 2. Grant Select on ALL Existing Tables
    RAISE NOTICE 'GRANT SELECT ON ALL TABLES IN SCHEMA % TO %;', target_schema, sync_user;

    -- 3. Grant Select on ALL Existing Sequences (important for serials)
    RAISE NOTICE 'GRANT SELECT ON ALL SEQUENCES IN SCHEMA % TO %;', target_schema, sync_user;

    -- 4. Ensure Future Tables are also readable (Default Privileges)
    RAISE NOTICE 'ALTER DEFAULT PRIVILEGES IN SCHEMA % GRANT SELECT ON TABLES TO %;', target_schema, sync_user;
    RAISE NOTICE 'ALTER DEFAULT PRIVILEGES IN SCHEMA % GRANT SELECT ON SEQUENCES TO %;', target_schema, sync_user;

    RAISE NOTICE '----------------------------------------------------------------';
END $$;
