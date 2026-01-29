#!/bin/bash

echo "Deleting Oracle Sink Connector..."
curl -X DELETE http://localhost:8083/connectors/oracle-sink

echo -e "\nDeleting PostgreSQL Source Connector..."
curl -X DELETE http://localhost:8083/connectors/postgres-source

echo -e "\nDone. You can now run ./setup-and-run.sh again."
