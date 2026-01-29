#!/bin/bash

# 1. Load environment variables standar
if [ -f ../.env ]; then
  source ../.env
elif [ -f .env ]; then
  source .env
fi

# =================================================================
# LOGIC PERBAIKAN: FORCE WHITELIST
# =================================================================
# Cek file include di folder saat ini atau parent folder
INCLUDE_FILE=""
if [ -f "include_tables.txt" ]; then
  INCLUDE_FILE="include_tables.txt"
elif [ -f "../include_tables.txt" ]; then
  INCLUDE_FILE="../include_tables.txt"
fi

if [ -n "$INCLUDE_FILE" ]; then
  echo "Found Whitelist File: $INCLUDE_FILE"
  
  # Parsing isi file: Hapus komentar (#), hapus baris kosong, gabungkan dengan koma
  INCLUDE_LIST_PARSED=$(grep -vE '^\s*#' "$INCLUDE_FILE" | sed 's/^[ \t]*//;s/[ \t]*$//' | grep -vE '^$' | tr '\n' ',' | sed 's/,$//')

  if [ -n "$INCLUDE_LIST_PARSED" ]; then
    echo "!!! FORCING TABLE WHITELIST MODE !!!"
    echo "Tables: $INCLUDE_LIST_PARSED"
    
    # KUNCI PERBAIKAN: 
    # Kita paksa SCHEMA_INCLUDE_LIST jadi kosong agar Debezium tunduk pada table list
    SCHEMA_INCLUDE_LIST=""
    TABLE_INCLUDE_LIST="$INCLUDE_LIST_PARSED"
  fi
else
  echo "No whitelist file found. Using .env configuration."
fi
# =================================================================

# Wait for Kafka Connect
echo "Waiting for Kafka Connect..."
while [[ "$(curl -s -o /dev/null -w ''%{http_code}'' http://localhost:8083/)" != "200" ]]; do
  sleep 5
done

# Logic JSON Builder
# Sekarang variabel SCHEMA_INCLUDE_LIST sudah pasti kosong jika whitelist aktif
if [ -n "$SCHEMA_INCLUDE_LIST" ]; then
  echo "Mode: SCHEMA sync ($SCHEMA_INCLUDE_LIST)"
  FILTER_CONFIG="\"schema.include.list\": \"$SCHEMA_INCLUDE_LIST\""
else
  echo "Mode: TABLE SPECIFIC sync ($TABLE_INCLUDE_LIST)"
  FILTER_CONFIG="\"table.include.list\": \"$TABLE_INCLUDE_LIST\""
fi

# Setup Key Columns (Opsional)
KEY_CONFIG_JSON=""
if [ -n "$MESSAGE_KEY_COLUMNS" ]; then
  KEY_CONFIG_JSON="\"message.key.columns\": \"$MESSAGE_KEY_COLUMNS\","
fi

echo "Registering PostgreSQL Source Connector..."

curl -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:8083/connectors/ -d '{
  "name": "postgres-source",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
    "tasks.max": "1",
    "database.hostname": "'"$PG_HOST"'", 
    "database.port": "'"$PG_PORT"'",
    "database.user": "'"$PG_USER"'",
    "database.password": "'"$PG_PASSWORD"'",
    "database.dbname": "'"$PG_DBNAME"'",
    
    '"$FILTER_CONFIG"', 
    '"$KEY_CONFIG_JSON"'
    
    "topic.prefix": "'"$TOPIC_PREFIX"'",
    "plugin.name": "pgoutput",
    "publication.autocreate.mode": "filtered",
    "slot.name": "debezium_slot_fix_v8", 
    "publication.name": "debezium_pub_fix_v8",
    
    "producer.override.compression.type": "gzip",
    "time.precision.mode": "connect",
    "decimal.handling.mode": "double",
    "include.schema.changes": "true",
    "tombstones.on.delete": "false"
  }
}'