# Southbound Monitoring

AnyLog / EdgeLake nodes can monitor themselves and the machine they run on. Three kinds of monitoring are supported:

| Monitoring | What it collects | Schedule policy ID | Table |
|------------|------------------|--------------------|-------|
| [Node](#node-monitoring) | CPU, free disk space, network packets / errors and operator summary stats | `node-monitoring` | `monitoring.node_insight` |
| [Syslog](#syslog-monitoring) | syslog messages received by the node's message broker | `syslog-monitoring` | `monitoring.syslog` |
| [Docker](#docker-monitoring) | Container insights (memory, disk I/O, network, CPU, processes) | `docker-monitoring` | `monitoring.docker_insight` |

Monitoring data can be:
* **Viewed** on a query node using `monitor operators`. You can then see it from the Remote-CLI.
* **Stored** on an operator node in a logical database called `monitoring`. The data is kept for 36 hours in 12-hour partitions.

## How Monitoring Starts

You don't need to start anything by hand. The node's config policy starts monitoring by default:

```anylog
"if !node_type == operator and $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/configure_dbms_monitoring.al",
"if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_node_monitoring.al",
"if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_syslog_monitoring.al",
"if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_docker_monitoring.al",
```

Each `schedule_*_monitoring.al` script follows the same pattern:
1. Check the blockchain for a `schedule` policy with the matching ID (`node-monitoring`, `syslog-monitoring` or `docker-monitoring`).
2. If the policy doesn't exist, create it and publish it with `node-deployment/policies/publish_policy.al`.
3. If the matching flag is enabled, apply it with `config from policy where id=<schedule id>`.

All nodes in the network share the policies, so the first node to start publishes each one and later nodes reuse it.

### Configuration Parameters

| Parameter | Description |
|-----------|-------------|
| `FORCE_DISABLE_ALL` | Environment variable. When `true`, the config policy skips every monitoring script |
| `disable_node_monitoring` | When `true`, the `node-monitoring` policy isn't applied |
| `syslog_monitoring` | When `true`, the `syslog-monitoring` policy is applied (operator / publisher only) |
| `docker_monitoring` | When `true`, the `docker-monitoring` policy is applied (operator / publisher only) |
| `store_monitoring` | When `true`, monitoring data is stored in the `monitoring` database, and the matching table policies are declared |
| `monitoring_frequency` | How often node stats, timestamps and disk space are collected |
| `docker_frequency` | How often Docker insights are pulled |
| `monitoring_db` | Database type for the `monitoring` logical database (such as `sqlite` or `psql`). For `psql`, `db_user`, `db_passwd`, `db_ip` and `db_port` are used |
| `view_monitoring_dest` | Query node (`IP:port`) that receives node insights through `monitor operators`. Found automatically if not set |
| `store_monitoring_dest` | Operator node (`IP:port`) that stores node insights from non-operator nodes through `stream`. Found automatically if not set |
| `enable_debug` | When `true`, scripts run with `set debug on` |

## Monitoring Database

[configure_dbms_monitoring.al](configure_dbms_monitoring.al) prepares the `monitoring` logical database on operator 
nodes. It's called from the config policy and from inside each schedule policy, and it only runs once per node (`monitoring_db_configured`).

1. **Secondary operators** (`is_main == false`) connect to `monitoring` only if their cluster (`cluster_name`) already holds monitoring data. Otherwise the script exits.
2. If `monitoring` isn't already connected, connect it using `monitoring_db` (and the PostgreSQL credentials when `monitoring_db == psql`).
3. Partition all tables by 12 hours on `insert_timestamp`, and schedule a job that drops old partitions every 12 hours, keeping the last 3 (36 hours of data):
```anylog
partition monitoring * using insert_timestamp by 12 hours
schedule time=12 hours and name="Monitoring - Drop Partitions" task drop partition where dbms=monitoring and table="*" and keep=3
```
4. If `store_monitoring == true`, declare the table policies for the enabled monitoring types:
   * [table_node_monitoring.al](table_node_monitoring.al) → `node_insight` (unless `disable_node_monitoring == true`)
   * [table_syslog_monitoring.al](table_syslog_monitoring.al) → `syslog` (if `syslog_monitoring == true`)
   * [table_docker_monitoring.al](table_docker_monitoring.al) → `docker_insight` (if `docker_monitoring == true`)

Table policies are shared on the blockchain. If a newly published table policy isn't visible locally yet, the script 
prints a warning and continues. The policy should appear after the next blockchain sync, which can take up to 60 seconds.

## Monitoring Destinations

[scheduled_params.al](scheduled_params.al) runs at the start of every schedule policy. For any destination that isn't 
already set, it schedules a task on scheduler 2 that looks the destination up on the blockchain every 300 seconds:

```anylog
<schedule scheduler = 2 and name=view_monitoring_dest and time=300 seconds and 
    task view_monitoring_dest = blockchain get query bring.ip_port>
    
<schedule scheduler = 2 and name=store_monitoring_dest and time=300 seconds and task 
    if not !store_monitoring_dest then store_monitoring_dest = blockchain get operator bring.last [*][ip] : [*][port]>
```

To send monitoring data to particular nodes, set `view_monitoring_dest` and / or `store_monitoring_dest` before the monitoring scripts run.

## Node Monitoring

[schedule_node_monitoring.al](schedule_node_monitoring.al) declares and applies the `node-monitoring` schedule policy. It runs on every node type unless `disable_node_monitoring == true`.

The policy runs on its own scheduler (`run scheduler 2`) and:
1. Collects operator summary stats (`get stats where service = operator and topic = summary`) and a timestamp every `monitoring_frequency`.
2. Collects free disk space, CPU %, packets sent / received and network errors (`errin` + `errout`) every 30 seconds.
3. Shares the result locally and with `view_monitoring_dest` through `monitor operators`.
4. If `store_monitoring == true`:
   * **Operator**: streams the data into `monitoring.node_insight` locally.
   * **Any other node type**: streams the data to `store_monitoring_dest` with `run client`.

**Manual Command**
```anylog
process !local_scripts/southbound-monitoring/schedule_node_monitoring.al
```

**Sample Data**
```json
{
  "node name": "anylog-query@172.232.20.156:32348",
  "status": "Active",
  "operational time": "00:00:00",
  "processing time": "00:00:00",
  "elapsed time": "00:00:30",
  "new rows": 0,
  "total rows": 0,
  "new errors": 0,
  "total errors": 0,
  "avg. rows/sec": 0.0,
  "timestamp": "2024-09-19 15:34:50.112695",
  "node type": "query",
  "Free Space Percent": 65.43,
  "CPU Percent": 1.1,
  "Packets Recv": 205093,
  "Packets Sent": 201552,
  "Network Error": 0
}
```

**Table Schema** (`monitoring.node_insight`)
```sql
CREATE TABLE IF NOT EXISTS node_insight(
    row_id SERIAL PRIMARY KEY,
    insert_timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tsd_name CHAR(3),
    tsd_id INT,
    node_name varchar,
    status varchar,
    operational_time INTERVAL,
    processing_time INTERVAL,
    elapsed_time INTERVAL,
    new_rows INT,
    total_rows INT,
    new_errors INT,
    total_errors INT,
    avg_rows_sec FLOAT,
    timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    node_type char(9),
    free_space_percent FLOAT,
    cpu_percent FLOAT,
    packets_recv INT,
    packets_sent INT,
    network_error INT
);
```

## Syslog Monitoring

[schedule_syslog_monitoring.al](schedule_syslog_monitoring.al) declares and applies the `syslog-monitoring` schedule 
policy. It only runs on **operator** and **publisher** nodes, and is applied when `syslog_monitoring == true`.

The policy prepares the monitoring destinations and database, then declares a message rule (named after the node) that 
accepts syslog from any IP and stores it in `monitoring.syslog`, with the source IP added to each row:

```anylog
set msg rule !syslog_name if ip = * then dbms = monitoring and table = syslog and extend = ip and syslog = true
get msg rules
```

**Prerequisites**
1. **Enable Message Broker**: Deploy the node with a message broker port (`ANYLOG_BROKER_PORT`) so it can receive 
syslog messages.
2. **Configure rsyslog**: Point rsyslog on the source machine(s) to the node's broker IP and port. The full process is 
described in the [syslog documentation](https://github.com/AnyLog-co/documentation/blob/master/using%20syslog.md).

**Manual Command**
```anylog
process !local_scripts/southbound-monitoring/schedule_syslog_monitoring.al
```

**Table Schema** (`monitoring.syslog`)
```sql
CREATE TABLE IF NOT EXISTS syslog(
    row_id SERIAL PRIMARY KEY,
    insert_timestamp TIMESTAMP NOT NULL DEFAULT NOW(),
    tsd_name CHAR(3),
    tsd_id INT,
    source_ip cidr,
    priority int,
    timestamp timestamp not null default now(),
    hostname varchar,
    tag varchar,
    message varchar
);
```

## Docker Monitoring

[schedule_docker_monitoring.al](schedule_docker_monitoring.al) declares and applies the `docker-monitoring` schedule 
policy. It only runs on **operator** and **publisher** nodes, and is applied when `docker_monitoring == true`.

The node needs access to the Docker socket (`/var/run/docker.sock`). If the socket is missing, the script prints an 
error and skips Docker monitoring. When deploying with our [docker-compose](https://github.com/AnyLog-co/docker-compose), 
the socket is mounted automatically.

The policy prepares the monitoring destinations and database (operators only), then starts a scheduled pull of 
container insights into `monitoring.docker_insight`:

```anylog
<run scheduled pull where 
    name = docker_insights and 
    type = docker and 
    frequency = !docker_frequency and 
    continuous = false and 
    dbms = monitoring and 
    table = docker_insight>

get scheduled pull
```

**Manual Command**
```anylog
process !local_scripts/southbound-monitoring/schedule_docker_monitoring.al
```

**Table Schema** (`monitoring.docker_insight`)
```sql
CREATE TABLE IF NOT EXISTS docker_insight(
    row_id SERIAL PRIMARY KEY,
    insert_timestamp TIMESTAMP NOT NULL,
    tsd_name CHAR(3), tsd_id INT,
    hostname VARCHAR, container VARCHAR,
    created TIMESTAMP,
    timestamp TIMESTAMP NOT NULL,
    uptime INTERVAL,
    memory_usage_bytes BIGINT,
    disk_read_bytes BIGINT,
    disk_write_bytes BIGINT,
    network_rx_packets INT,
    network_tx_packets INT,
    user_id INT,
    process_id INT,
    parent_process_id INT,
    cpu_usage FLOAT,
    start_time CHAR(5),
    terminal CHAR(5),
    cpu_time INTERVAL,
    command VARCHAR
);
```

## Remote Applying of Policies

Because the schedule policies are stored on the blockchain, a node that already has the needed variables set can apply 
one directly:

```anylog
config from policy where id=node-monitoring
config from policy where id=syslog-monitoring
config from policy where id=docker-monitoring
```