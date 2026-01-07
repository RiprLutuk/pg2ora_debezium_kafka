#!/bin/bash

# Load environment variables
source .env

# Wait for Kafka Connect to be ready
echo "Waiting for Kafka Connect to start..."
while [[ "$(curl -s -o /dev/null -w ''%{http_code}'' http://localhost:8083/)" != "200" ]]; do
  sleep 5
done

# Register PostgreSQL Source Connector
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
    "table.include.list": "'"$TABLE_INCLUDE_LIST"'", 
    "message.key.columns": "'"$MESSAGE_KEY_COLUMNS"'",
    "topic.prefix": "'"$TOPIC_PREFIX"'",
    "plugin.name": "pgoutput",
    "publication.autocreate.mode": "filtered",
    "slot.name": "debezium_slot_fix",
    "publication.name": "debezium_publication_fix",
    "decimal.handling.mode": "double",
    "include.schema.changes": "true"
  }
}'
