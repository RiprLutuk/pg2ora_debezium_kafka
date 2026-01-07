#!/bin/bash

# Load environment variables
source .env

# Register Oracle Sink Connector
echo "Registering Oracle Sink Connector..."
curl -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:8083/connectors/ -d '{
  "name": "oracle-sink",
  "config": {
    "connector.class": "io.confluent.connect.jdbc.JdbcSinkConnector",
    "tasks.max": "1",
    "topics.regex": "'"$TOPIC_PREFIX"'.public.(.*)",
    "connection.url": "jdbc:oracle:thin:@'"$ORA_HOST"':'"$ORA_PORT"':'"$ORA_SID"'",
    "connection.user": "'"$ORA_USER"'",
    "connection.password": "'"$ORA_PASSWORD"'",
    "auto.create": "false",
    "auto.evolve": "false",
    "insert.mode": "upsert",
    "pk.mode": "record_key",
    "delete.enabled": "true",
    "quote.sql.identifiers": "never",
    "transforms": "unwrap,route",
    "transforms.unwrap.type": "io.debezium.transforms.ExtractNewRecordState",
    "transforms.unwrap.drop.tombstones": "false",
    "transforms.route.type": "org.apache.kafka.connect.transforms.RegexRouter",
    "transforms.route.regex": "'"$TOPIC_PREFIX"'.public.(.*)",
    "transforms.route.replacement": "'"$TARGET_SCHEMA_PREFIX"'.$1"
  }
}'
