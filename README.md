# PostgreSQL to Oracle Real-Time Sync (Debezium + Kafka Connect)

This project implements a robust real-time data synchronization pipeline from **PostgreSQL** to **Oracle Database** using **Debezium**, **Kafka**, and **Kafka Connect**.

It is designed to handle enterprise scenarios, including:
-   **No Primary Keys**: Syncs tables without PKs using `REPLICA IDENTITY FULL` and Composite Keys.
-   **Case Sensitivity**: Handles Postgres (lowercase) to Oracle (uppercase) mapping automatically.
-   **Schema Mapping**: Maps generic Postgres schemas to specific Oracle schemas.
-   **External Databases**: Connects to existing AWS RDS and Oracle instances (not just local containers).

## Architecture

```mermaid
graph LR
    PG[(PostgreSQL)] -->|WAL Logs| Debezium[Debezium Source]
    Debezium -->|JSON Events| Kafka{Kafka Broker}
    Kafka -->|Sink Task| JDBC[JDBC Sink Connector]
    JDBC -->|Upsert/Delete| Oracle[(Oracle DB)]
```

## Prerequisites

-   Docker & Docker Compose
-   PostgreSQL DB (Source) with `wal_level = logical`.
-   Oracle DB (Target).
-   Oracle JDBC Driver (`ojdbc8.jar`) - *Placed in the project root*.

## Installation & Setup

1.  **Clone the Repository**
    ```bash
    git clone https://github.com/RiprLutuk/pg2ora_debezium_kafka.git
    cd pg2ora_debezium_kafka
    ```

2.  **Prepare Oracle Driver**
    Due to licensing, you must provide `ojdbc8.jar` manually or ensure it downloads during build (current setup attempts download).
    If you have a specific version, place `ojdbc8.jar` in this folder.

3.  **Configure Environment**
    Copy the example config and edit it with your credentials.
    ```bash
    cp .env.example .env
    nano .env
    ```
    *   **Crucial Configs:**
        *   `PG_HOST`, `PG_USER`, `PG_PASSWORD`
        *   `ORA_HOST`, `ORA_USER`, `ORA_PASSWORD`, `ORA_SID`
        *   `TOPIC_PREFIX`: Use a unique prefix (e.g., `pg_fix`) to avoid reading old Kafka data.

4.  **Prepare Database (PostgreSQL)**
    If your table **DOES NOT** have a Primary Key, run this on Postgres to enable full update/delete support:
    ```sql
    ALTER TABLE public.your_table_name REPLICA IDENTITY FULL;
    ```

5.  **Build and Start Infrastructure**
    ```bash
    docker-compose up -d --build
    ```
    Wait ~30 seconds for Kafka Connect to start (listen on port 8083).

## Usage

### 1. Register Connectors
We use shell scripts to register the connectors via curl.

**Step 1: Register Source (Debezium)**
```bash
./register-source.sh
```
*Reads data from Postgres and writes to Kafka topics.*

**Step 2: Register Sink (Oracle)**
```bash
./register-sink.sh
```
*Reads from Kafka and Upserts into Oracle.*

### 2. Monitoring
Access **Kafka UI** to view topics, messages, and consumer groups:
-   **URL**: `http://localhost:8080`

## Debugging Guide (Troubleshooting)

### Common Issues & Solutions

#### 1. Data Not Appearing in Oracle ("Silent Failure")
*   **Symptom**: Source works, Topic has data, but Oracle table is empty.
*   **Cause**: Case sensitivity. Postgres sends `table_name`, Oracle expects `TABLE_NAME`.
*   **Solution**: We configured `quote.sql.identifiers="never"` in the Sink.
    *   *Check*: Ensure you query Oracle **without quotes**:
        ```sql
        SELECT * FROM TARGET_SCHEMA.TABLE_NAME; -- Correct
        ```

#### 2. "Null Key" Error (ConnectException)
*   **Error**: `...requires records with a non-null key... but found record with a null key.`
*   **Cause**: Table has no Primary Key, so Debezium sends null keys by default.
*   **Solution**:
    1.  Ensure `ALTER TABLE ... REPLICA IDENTITY FULL`.
    2.  Check `register-source.sh` has `message.key.columns`.
    3.  **Important**: Change `TOPIC_PREFIX` in `.env` if you have old "bad" data in Kafka.

#### 3. Connector Failed / Crashed
*   **Check Status**:
    ```bash
    curl -s http://localhost:8083/connectors/oracle-sink/status | jq
    ```
*   **Check Logs**:
    ```bash
    docker-compose logs --tail=100 connect
    ```
    *Look for "Caused by..." to find the root SQL or Network error.*

#### 4. Delete Not Syncing
*   **Cause**: Sink config `pk.mode` is set to `none`.
*   **Solution**: Ensure `pk.mode` is `record_key` and `delete.enabled` is `true`. (Already configured in this project).

## Useful Commands

**Reset Everything (Delete Connectors)**
```bash
./delete-connectors.sh
```

**Restart Sink Connector**
```bash
curl -X POST http://localhost:8083/connectors/oracle-sink/restart
```

**Check Consumer Lag (Is Oracle behind?)**
```bash
docker-compose exec kafka /kafka/bin/kafka-consumer-groups.sh --bootstrap-server kafka:9092 --describe --group connect-oracle-sink
```
