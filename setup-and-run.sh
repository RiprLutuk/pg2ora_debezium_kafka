#!/bin/bash

# Load environment variables
source .env

echo "=========================================================="
echo "   PostgreSQL to Oracle Sync - One Click Setup"
echo "=========================================================="

# 1. Validate Config
if [ -z "$PG_HOST" ] || [ -z "$PG_PASSWORD" ]; then
  echo "Error: .env file not valid or missing credentials."
  exit 1
fi

SCHEMA=${SCHEMA_INCLUDE_LIST:-public}
EXCLUDE_FILE="exclude_tables.txt"
EXCLUDE_LIST=""

# Read Exclude List from File (if exists)
if [ -f "$EXCLUDE_FILE" ]; then
    echo "Found $EXCLUDE_FILE. Reading exclusions..."
    # 1. Strip comments
    # 2. Trim leading/trailing whitespace
    # 3. Remove empty lines
    # 4. Join with commas
    EXCLUDE_LIST=$(grep -vE '^\s*#' "$EXCLUDE_FILE" | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -vE '^$' | tr '\n' ',' | sed 's/,$//')
fi

# ==========================================================
# NEW: Handle Include List (Whitelist Strategy)
# ==========================================================
INCLUDE_FILE="include_tables.txt"
if [ -f "$INCLUDE_FILE" ]; then
    echo "Found $INCLUDE_FILE. Switching to Whitelist mode..."
    
    # Parse file
    INCLUDE_LIST_PARSED=$(grep -vE '^\s*#' "$INCLUDE_FILE" | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -vE '^$' | tr '\n' ',' | sed 's/,$//')
    
    if [ -n "$INCLUDE_LIST_PARSED" ]; then
        echo "Configuring specific tables: $INCLUDE_LIST_PARSED"
        
        # Override Environment Variables to force Table-level sync
        export SCHEMA_INCLUDE_LIST=""
        export TABLE_INCLUDE_LIST="$INCLUDE_LIST_PARSED"
        
        # In Whitelist mode, we ignore the Exclude list to avoid conflicts
        EXCLUDE_LIST=""
        
        # Also limit the 'Auto Replica Identity' and 'Key Fetch' to ONLY these tables
        # We need to convert to Postgres Array format for the SQL scripts
        PG_ARRAY_INCLUDES="'${INCLUDE_LIST_PARSED//,/\',\'}'"
        PG_ARRAY_INCLUDES="ARRAY[$PG_ARRAY_INCLUDES]::TEXT[]"
    else
        echo "Warning: $INCLUDE_FILE is empty. Reverting to Schema mode."
    fi
fi

# Fallback to .env variable if file is empty/missing
if [ -z "$EXCLUDE_LIST" ] && [ -n "$TABLE_EXCLUDE_LIST" ]; then
    EXCLUDE_LIST=$TABLE_EXCLUDE_LIST
fi

# Count items for nice logging
if [ -n "$EXCLUDE_LIST" ]; then
    EXCLUDE_COUNT=$(echo "$EXCLUDE_LIST" | tr ',' '\n' | wc -l)
else
    EXCLUDE_COUNT=0
fi

# Convert comma-separated exclude list to Postgres Array format: 'table1','table2'
if [ -n "$EXCLUDE_LIST" ]; then
    # Replace , with ',' and wrap in '
    PG_ARRAY_FORMAT="'${EXCLUDE_LIST//,/\',\'}'"
    PG_ARRAY_FORMAT="ARRAY[$PG_ARRAY_FORMAT]::TEXT[]"
else
    PG_ARRAY_FORMAT="ARRAY[]::TEXT[]"
fi

# Export EXCLUDE_LIST so register-source.sh can pick it up
export TABLE_EXCLUDE_LIST="$EXCLUDE_LIST"

echo "Target Schema    : $SCHEMA"
echo "Excluded Tables  : $EXCLUDE_COUNT tables configured"
echo "----------------------------------------------------------"

# Ensure PG_ARRAY_INCLUDES is set
if [ -z "$PG_ARRAY_INCLUDES" ]; then
    PG_ARRAY_INCLUDES="ARRAY[]::TEXT[]"
fi

# Run Auto-Configuration on Postgres
echo "[1/4] Applying REPLICA IDENTITY FULL to source tables..."
echo "      (Connecting to $PG_HOST as $PG_USER)"

# We use docker run postgres to execute psql without installing it locally
docker run --rm -e PGPASSWORD=$PG_PASSWORD postgres:13 \
  psql -h $PG_HOST -U $PG_USER -d $PG_DBNAME -t \
  -v target_schema="$SCHEMA" \
  -v excluded_tables="$PG_ARRAY_FORMAT" \
  -v included_tables="$PG_ARRAY_INCLUDES" \
  -f /dev/stdin < sql/apply_replica_identity.sql

echo "[2/4] Loading Key Column Configuration..."

# Priority: 1. key_columns.txt file, 2. Dynamic fetch from DB
KEY_COLUMNS_FILE="key_columns.txt"

if [ -f "$KEY_COLUMNS_FILE" ]; then
    # Parse file: strip comments, trim whitespace, join with semicolons
    KEY_CONFIG=$(grep -vE '^\s*#' "$KEY_COLUMNS_FILE" | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -vE '^$' | tr '\n' ';' | sed 's/;$//')
    
    if [ -n "$KEY_CONFIG" ]; then
        KEY_COUNT=$(echo "$KEY_CONFIG" | tr ';' '\n' | wc -l)
        echo "      Loaded $KEY_COUNT table(s) from $KEY_COLUMNS_FILE"
        export MESSAGE_KEY_COLUMNS="$KEY_CONFIG"
    else
        echo "      Warning: $KEY_COLUMNS_FILE is empty."
    fi
else
    echo "      No key_columns.txt found. Fetching from database..."
    KEY_CONFIG=$(docker run --rm -e PGPASSWORD=$PG_PASSWORD postgres:13 \
      psql -h $PG_HOST -U $PG_USER -d $PG_DBNAME -t \
      -v target_schema="$SCHEMA" \
      -v excluded_tables="$PG_ARRAY_FORMAT" \
      -v included_tables="$PG_ARRAY_INCLUDES" \
      -f /dev/stdin < sql/fetch_key_config.sql)

    # Trim whitespace
    KEY_CONFIG=$(echo "$KEY_CONFIG" | xargs)

    if [ -z "$KEY_CONFIG" ]; then
        echo "      Warning: No tables found or config empty."
    else
        echo "      Config fetched successfully (${#KEY_CONFIG} chars)."
        export MESSAGE_KEY_COLUMNS="$KEY_CONFIG"
    fi
fi

echo "[3/4] Registering Source Connector..."
./scripts/register-source.sh

echo "[4/4] Registering Sink Connector..."
./scripts/register-sink.sh

echo "=========================================================="
echo "   Setup Complete! Sync should start shortly."
echo "=========================================================="
