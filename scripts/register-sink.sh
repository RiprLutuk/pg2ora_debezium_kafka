#!/bin/bash
if [ -f ../.env ]; then source ../.env; elif [ -f .env ]; then source .env; fi

echo "Registering Oracle Sink Connector (Final Fix)..."

curl -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:8083/connectors/ -d '{
  "name": "oracle-sink",
  "config": {
    "connector.class": "io.confluent.connect.jdbc.JdbcSinkConnector",
    "tasks.max": "1",
    "topics.regex": "'"$TOPIC_PREFIX"'.public.(.*)",
    "connection.url": "jdbc:oracle:thin:@'"$ORA_HOST"':'"$ORA_PORT"':'"$ORA_SID"'",
    "connection.user": "'"$ORA_USER"'",
    "connection.password": "'"$ORA_PASSWORD"'",
    
    "key.converter": "org.apache.kafka.connect.json.JsonConverter",
    "key.converter.schemas.enable": "true",
    "value.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter.schemas.enable": "true",

    "insert.mode": "upsert",
    "pk.mode": "record_value",
    "pk.fields": "",
    "delete.enabled": "false",
    
    "auto.create": "false",
    "auto.evolve": "false",
    "quote.sql.identifiers": "never",
    
    "batch.size": "100",
    "consumer.override.max.poll.records": "100",
    
    "transforms": "unwrap,route",
    "transforms.unwrap.type": "io.debezium.transforms.ExtractNewRecordState",
    "transforms.unwrap.drop.tombstones": "true",
    
    "transforms.route.type": "org.apache.kafka.connect.transforms.RegexRouter",
    "transforms.route.regex": "'"$TOPIC_PREFIX"'.public.(.*)",
    
    "_comment": "TRICK: $1 diubah jadi UPPERCASE di regex replacement tidak bisa langsung. Kita andalkan quote never.",
    "transforms.route.replacement": "TEST.$1"
  }
}'