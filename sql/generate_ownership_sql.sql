-- ===================================================================================
-- SQL GENERATOR: TRANSFER OWNERSHIP
-- ===================================================================================
-- Run this script in DBeaver/pgAdmin.
-- It will NOT execute changes. It will GENERATE the SQL commands for you.
-- Copy the output and give it to your DBA (or run as Superuser).
-- ===================================================================================

DO $$
DECLARE
    -- The schema containing the tables
    target_schema TEXT := 'public';
    
    -- The role currently owning the tables (Source)
    current_owner TEXT := 'old_owner_role'; -- e.g. holdco_app_itbaoss
    
    -- The role that NEEDS ownership (Destination - your sync user)
    new_owner     TEXT := 'new_owner_role'; -- e.g. holdco_user_itbaoss
    
    rec RECORD;
BEGIN
    RAISE NOTICE '----------------------------------------------------------------';
    RAISE NOTICE '-- GENERATED COMMAND TO TRANSFER EVERYTHING';
    RAISE NOTICE '-- FROM % TO %', current_owner, new_owner;
    RAISE NOTICE '----------------------------------------------------------------';

    -- This command moves ALL tables, sequences, views, etc. from old user to new user.
    -- Required: executed by a member of both roles (or superuser).
    RAISE NOTICE 'REASSIGN OWNED BY % TO %;', current_owner, new_owner;
    
    RAISE NOTICE '----------------------------------------------------------------';
END $$;
