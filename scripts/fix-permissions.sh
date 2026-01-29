#!/bin/bash

# Load environment variables
if [ -f ../.env ]; then
  source ../.env
elif [ -f .env ]; then
  source .env
fi

echo "=========================================================="
echo "   Fix Table Ownership (PostgreSQL)"
echo "=========================================================="

if [ -z "$PG_HOST" ] || [ -z "$PG_PASSWORD" ]; then
  echo "Error: .env file not valid or missing credentials."
  exit 1
fi

SCHEMA=${SCHEMA_INCLUDE_LIST:-public}
OWNER=$PG_USER

echo "Target Schema : $SCHEMA"
echo "New Owner     : $OWNER"
echo "----------------------------------------------------------"
echo "Are you sure you want to change ownership of ALL tables in '$SCHEMA' to '$OWNER'?"
echo "This requires '$OWNER' to have sufficient privileges."
read -p "Continue? (y/N) " confirm

if [[ $confirm != [yY] && $confirm != [yY][eE][sS] ]]; then
    echo "Cancelled."
    exit 0
fi

echo "Applying ownership changes..."

# Run SQL via Docker
docker run --rm -e PGPASSWORD=$PG_PASSWORD postgres:13 \
  psql -h $PG_HOST -U $PG_USER -d $PG_DBNAME -t \
  -v target_schema="$SCHEMA" \
  -v new_owner="$OWNER" \
  -f /dev/stdin < ../sql/fix_ownership.sql

echo "=========================================================="
echo "   Ownership fix attempted."
echo "=========================================================="
