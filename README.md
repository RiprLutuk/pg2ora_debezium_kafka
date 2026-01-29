# PostgreSQL to Oracle Real-Time Sync

![Architecture](docs/pg2ora_architecture.png)

Robust real-time data synchronization from **PostgreSQL** to **Oracle Database** using **Debezium**, **Kafka**, and **Kafka Connect**.

## Features

- **No Primary Keys**: Syncs tables without PKs using `REPLICA IDENTITY FULL` and composite keys
- **Case Sensitivity**: Automatic Postgres (lowercase) → Oracle (UPPERCASE) mapping
- **Schema Mapping**: Maps Postgres schemas to specific Oracle target schemas
- **File-Based Configuration**: Easy-to-maintain config files for tables, exclusions, and key columns
- **One-Click Setup**: Automated script handles all configuration

## Architecture

```mermaid
graph LR
    PG[(PostgreSQL)] -->|WAL Logs| Debezium[Debezium Source]
    Debezium -->|JSON Events| Kafka{Kafka Broker}
    Kafka -->|Sink Task| JDBC[JDBC Sink Connector]
    JDBC -->|Upsert/Delete| Oracle[(Oracle DB)]
```

## Project Structure

```
sync_pg2ora/
├── .env                    # Environment config (credentials, prefixes)
├── .env.example            # Template for .env
├── docker-compose.yml      # Infrastructure (Kafka, Zookeeper, Connect, Kafka UI)
├── Dockerfile-connect      # Custom Kafka Connect image with JDBC drivers
├── setup-and-run.sh        # Main automation script (one-click setup)
├── ojdbc8.jar              # Oracle JDBC driver
│
├── include_tables.txt      # Whitelist: Tables to sync (one per line)
├── exclude_tables.txt      # Blacklist: Tables to exclude (one per line)
├── key_columns.txt         # Key column configuration for each table
│
├── scripts/
│   ├── register-source.sh  # Register Debezium PostgreSQL source connector
│   ├── register-sink.sh    # Register JDBC Oracle sink connector
│   ├── delete-connectors.sh # Delete all connectors (for reset)
│   └── fix-permissions.sh  # Fix PostgreSQL table permissions
│
└── sql/
    ├── apply_replica_identity.sql  # Auto-apply REPLICA IDENTITY FULL
    ├── fetch_key_config.sql        # Fetch column info for message.key.columns
    ├── fix_ownership.sql           # Fix table ownership issues
    ├── generate_grant_sql.sql      # Generate GRANT SELECT statements
    └── generate_ownership_sql.sql  # Generate ownership transfer SQL
```

## Quick Start

### 1. Prerequisites

- **Docker & Docker Compose** (v2.0+)
- **PostgreSQL** (source) with `wal_level = logical` enabled
- **Oracle** (target) with tables already created
- **Oracle JDBC Driver** (`ojdbc8.jar`)

### 2. Download Oracle JDBC Driver

The Oracle JDBC driver is required for the sink connector. Download it from Oracle:

**Option A: Direct Download (Recommended)**

1. Go to [Oracle JDBC Downloads](https://www.oracle.com/database/technologies/appdev/jdbc-downloads.html)
2. Download `ojdbc8.jar` (for Oracle 19c/21c) or `ojdbc11.jar` (for Oracle 23c)
3. Place the file in the project root directory

**Option B: Maven Repository**

```bash
# Download from Maven Central (no Oracle account required)
curl -L -o ojdbc8.jar https://repo1.maven.org/maven2/com/oracle/database/jdbc/ojdbc8/21.9.0.0/ojdbc8-21.9.0.0.jar
```

### 3. Download Kafka Connect JDBC Connector

The Kafka Connect JDBC Connector is required for writing data to Oracle:

```bash
# Download from Confluent Hub
curl -L -o kafka-connect-jdbc.zip https://d1i4a15mxbxib1.cloudfront.net/api/plugins/confluentinc/kafka-connect-jdbc/versions/10.7.4/confluentinc-kafka-connect-jdbc-10.7.4.zip

# Extract
unzip kafka-connect-jdbc.zip
```

After extraction, you should have:

```
confluentinc-kafka-connect-jdbc-10.7.4/
└── lib/
    ├── kafka-connect-jdbc-10.7.4.jar
    └── ... (other dependencies)
```

> **Note:** If you need to connect to Oracle from your host machine (for debugging), you can install [Oracle Instant Client](https://www.oracle.com/database/technologies/instant-client/downloads.html). However, this is optional since the Kafka Connect container already includes all necessary drivers.

### 4. Configuration

```bash
# Copy and edit environment config
cp .env.example .env
nano .env
```

**Key settings in `.env`:**

```bash
# PostgreSQL
PG_HOST=your-postgres-host
PG_USER=your_user
PG_PASSWORD=your_password
PG_DBNAME=your_database

# Oracle
ORA_HOST=your-oracle-host
ORA_PORT=1521
ORA_SID=ORCL
ORA_USER=your_user
ORA_PASSWORD=your_password

# Sync Settings
TOPIC_PREFIX=pg_sync_v1      # Change to reset Kafka topics
TARGET_SCHEMA_PREFIX=TEST    # Oracle target schema
```

### 3. Configure Tables

**Option A: Whitelist Mode (Recommended)**

Edit `include_tables.txt`:

```
# Tables to sync (one per line)
public.users
public.orders
public.products
```

**Option B: Schema Mode with Exclusions**

Leave `include_tables.txt` empty and edit `exclude_tables.txt`:

```
# Tables to exclude
public.logs
public.temp_data
```

### 4. Configure Key Columns

Edit `key_columns.txt` to specify which columns identify each row:

```
# Format: schema.table:column1,column2
# Use unique/PK columns for best performance

# Table with Primary Key
public.users:id

# Table with composite key
public.order_items:order_id,product_id

# Table without PK (use all columns - NOT recommended)
public.logs:timestamp,message,level
```

> **Important:** Tables WITHOUT proper key columns will INSERT new rows instead of UPDATE when data changes.

### 5. Run Setup

```bash
# Build and start infrastructure
docker-compose up -d --build

# Wait ~30 seconds for Kafka Connect to start

# Run automation script
chmod +x setup-and-run.sh
./setup-and-run.sh
```

The script will:

1. Apply `REPLICA IDENTITY FULL` to all tables
2. Load key column configuration
3. Register source and sink connectors
4. Start syncing data

### 6. Monitor

- **Kafka UI**: <http://localhost:6001>
- **Connector Status**:

  ```bash
  curl -s http://localhost:8083/connectors/postgres-source/status | jq
  curl -s http://localhost:8083/connectors/oracle-sink/status | jq
  ```

## Key Concepts

### Primary Keys and Updates

For CDC (Change Data Capture) to work correctly with UPDATEs:

| Scenario | Behavior |
|----------|----------|
| Table has PK | ✅ Updates work correctly |
| Table has unique column | ✅ Use that column in `key_columns.txt` |
| Table has NO unique column | ⚠️ Updates become INSERTs (duplicates) |

**Solution for tables without PK:**

```sql
-- Add auto-increment ID in PostgreSQL
ALTER TABLE public.your_table ADD COLUMN id SERIAL PRIMARY KEY;
```

### Changing Topic Prefix

If you encounter errors or want a fresh start:

1. Edit `.env`: Change `TOPIC_PREFIX=pg_sync_v2`
2. Run: `./scripts/delete-connectors.sh && ./setup-and-run.sh`

This creates new Kafka topics, ignoring old "bad" data.

## Troubleshooting

### "Null Key" Error

```
...requires records with a non-null key... but found record with a null key.
```

**Cause:** Table not in `key_columns.txt` or missing `REPLICA IDENTITY FULL`.

**Solution:**

1. Add table to `key_columns.txt`
2. Change `TOPIC_PREFIX` in `.env`
3. Re-run `./setup-and-run.sh`

### "Commit of offsets timed out"

**Cause:** Oracle is slow to respond (network or load issue).

**Solution:**

1. Check Oracle server load
2. Add index on key columns in Oracle
3. Reduce batch size in `scripts/register-sink.sh`

### Updates Become INSERTs (Duplicates)

**Cause:** Table has no unique key, or key column values are changing.

**Solution:**

1. Add a proper PK/unique column to the table
2. Update `key_columns.txt` to use that column
3. Reset with new `TOPIC_PREFIX`

### Connector Not Running

```bash
# Check status
curl -s http://localhost:8083/connectors/oracle-sink/status | jq

# View logs
docker-compose logs --tail=100 connect | grep -i error

# Restart connector
curl -X POST http://localhost:8083/connectors/oracle-sink/restart
```

## Useful Commands

```bash
# Delete all connectors (reset)
./scripts/delete-connectors.sh

# Full restart
docker-compose down && docker-compose up -d && sleep 30 && ./setup-and-run.sh

# Check Kafka topics
docker exec sync_pg2ora_kafka_1 kafka-topics --bootstrap-server localhost:9092 --list

# View connector config
curl -s http://localhost:8083/connectors/postgres-source/config | jq
```

## Performance Tuning

For large tables or high throughput:

1. **Batch Size** (in `scripts/register-sink.sh`):

   ```json
   "batch.size": "100",
   "consumer.override.max.poll.records": "100"
   ```

2. **Oracle Indexes**: Ensure indexes exist on key columns for fast lookups.

3. **Single-Column Keys**: Use single unique columns instead of composite keys when possible.

## Authors

- **Developer**: [RiprLutuk](https://github.com/RiprLutuk)
- **AI Assistant**: [Google Gemini](https://gemini.google.com) (Antigravity)

## License

MIT License - See [LICENSE](LICENSE) for details.
