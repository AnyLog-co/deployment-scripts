#----------------------------------------------------------------------------------------------------------------------#
# Create configuration policy based on variables
# :sample-master-policy:
# [{'config' : {'name' : 'master-anylog_co.-configs',
#              'company' : 'AnyLog Co.',
#              'ip' : '!external_ip',
#              'local_ip' : '!ip',
#              'port' : '!anylog_server_port.int',
#              'rest_port' : '!anylog_rest_port.int',
#              'threads' : '!tcp_threads.int',
#              'rest_threads' : '!rest_threads.int',
#              'rest_timeout' : '!rest_timeout.int',
#              'script' : [
#                   'process !local_scripts/node-deployment/policies/master_policy.al',
#                   'process !local_scripts/node-deployment/database/deploy_database.al',
#                   'run scheduler 1',
#                   'run blockchain sync where source=!blockchain_source and time=!blockchain_sync and dest=!blockchain_source != master and connection=!ledger_conn',
#                   'process !local_scripts/node-deployment/policies/monitoring_policy.al',
#                   'if !deploy_local_script == true    then process !local_scripts/node-deployment/loca'l_script.al'
#               ],
#              'id' : 'fd547a557d63e18d10335d8df59c2cfb',
#              'date' : '2024-02-05T01:14:22.204991Z',
#              'ledger' : 'global'}}]
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/policies/config_policy.al

on error ignore
:set-debug:
if !enable_debug == true then set debug on

set create_config = false

:config-by-node-type:
# extract policy ID if exists:
#   1. user defined ID as an env variable
#   2. user defined name as an AnyLg (<- env) variable
#   3. reuse based on existing content in policy
# validation
#   1. check whether exists in blockchain (by ID)
#   2. if exist goto config from policy 
#   3. if DNE but already exists then goto error 

process !local_scripts/node-deployment/policies/validate_node_policy.al

if $CONFIG_ID then config_id = $CONFIG_ID
else if not $CONFIG_ID and !config_name then config_id = blockchain get config where company=!company_name and name=!config_name and node_type=!node_type bring.first [*][id]
else if !is_policy then config_id = from !is_policy bring [*][config]

:check-policy:

if !config_id then is_config = blockchain get config where id = !config_id
if (!is_config or create_config == true)  and !config_id then goto config-policy
else if not !config_id and !create_config == true then goto declare-policy-error

:prepare-new-policy:

new_policy = ""
set policy new_policy [config] = {}
set policy new_policy [config][name] = !config_name
set policy new_policy [config][company] = !company_name
set policy new_policy [config][node_type] = !node_type
set policy new_policy [config][version] = !config_version
#if not !config_version then
#do set policy new_policy [config][version] = system grep -m1 "^version" !local_scripts/setup.cfg | awk -F " = " '{print $2}' | xargs

:network-configs:
# define networking configurations for the node - this includes which port (types) to open and whether binding is enabled
# the values are relative to the node configuration itself
process !local_scripts/node-deployment/policies/config_policy_networking.al

if !node_type == operator then goto operator-scripts
else if !node_type == publisher then goto publisher-scripts
else if !node_type == master or !node_type == query then goto master-query

:generic-node:
if !node_type == generic then
<do set policy new_policy [config][script] = [
    "process !local_scripts/node-deployment/database/deploy_database.al",
    "process !local_scripts/node-deployment/policies/node_name.al",
    "run scheduler 1",
    "process !local_scripts/orchestrator/orchestrator.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_node_monitoring.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_syslog_monitoring.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_docker_monitoring.al",

    "if $FORCE_DISABLE_ALL != true and !deploy_local_script == true    then process !local_scripts/node-deployment/local_script.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_external_script == true then process !local_scripts/node-deployment/external_services.al"
]>
do goto publish-policy

:master-query:
if !node_type == master or !node_type == query then
<do set policy new_policy [config][script] = [
    "process !local_scripts/node-deployment/database/deploy_database.al",
    "process !local_scripts/node-deployment/connect_blockchain.al",
    "process !local_scripts/node-deployment/policies/node_name.al",
    "process !local_scripts/orchestrator/orchestrator.al",
    "process !local_scripts/node-deployment/policies/node_policy.al",
    "run scheduler 1",
    "if $FORCE_DISABLE_ALL != true and !enable_mqtt == true then process !local_scripts/data-generator/data_generator.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_local_script == true    then process !local_scripts/node-deployment/local_script.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_external_script == true then process !local_scripts/node-deployment/external_services.al"
]>

do goto publish-policy

:publisher-scripts:
#     "run publisher where archive_json=true and compress_json=!compress_file and compress_sql=!compress_file and dbms_name=!dbms_file_location and table_name=!table_file_location",

if !node_type == publisher then
<do set policy new_policy [config][script] = [
    "process !local_scripts/node-deployment/database/deploy_database.al",
    "process !local_scripts/node-deployment/connect_blockchain.al",
    "process !local_scripts/node-deployment/policies/node_name.al",
    "process !local_scripts/orchestrator/orchestrator.al",
    "process !local_scripts/node-deployment/policies/node_policy.al",
    "run scheduler 1",
    "set buffer threshold where time=!threshold_time and volume=!threshold_volume and write_immediate=false",
    "run streamer",
    "schedule name=remove_archive and time=1 day and task delete archive where days = !archive_delete",
    "if !enable_aggregations == true then process !local_scripts/sample-scripts/aggregation.al",
    "process !local_scripts/southbound-monitoring/schedule_node_monitoring.al",
    "process !local_scripts/southbound-monitoring/schedule_syslog_monitoring.al",
    "process !local_scripts/southbound-monitoring/schedule_docker_monitoring.al",
    "if $FORCE_DISABLE_ALL != true and  !enable_mqtt == true then process !local_scripts/data-generator/data_generator.al",
    "if $FORCE_DISABLE_ALL != true and !enable_video_streaming == true then process !local_scripts/southbound-video-streaming/video_ai.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_local_script == true    then process !local_scripts/node-deployment/local_script.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_mqtt_clients == true then process !local_scripts/node-deployment/mqtt_clients.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_external_script == true then process !local_scripts/node-deployment/external_services.al"
]>
do goto publish-policy

:operator-scripts:
<set policy new_policy [config][script] = [
    "process !local_scripts/node-deployment/database/deploy_database.al",
    "process !local_scripts/node-deployment/connect_blockchain.al",
    "process !local_scripts/node-deployment/policies/node_name.al",
    "process !local_scripts/orchestrator/orchestrator.al",
    "process !local_scripts/node-deployment/policies/cluster_policy.al",
    "process !local_scripts/node-deployment/policies/node_policy.al",
    "run scheduler 1",
    "set buffer threshold where time=!threshold_time and volume=!threshold_volume and write_immediate=!write_immediate",
    "run streamer",
    "if !disable_ha == false then run data distributor",
    "if !disable_ha == false then run data consumer where start_date=!start_date",
    "if !operator_id and !blockchain_source != master then run operator where create_table=!create_table and update_tsd_info=!update_tsd_info and compress_json=!compress_file and compress_sql=!compress_sql and archive_json=!archive and archive_sql=!archive_sql and blockchain=!blockchain_source and policy=!operator_id and threads=!operator_threads.int",
    "if !operator_id and !blockchain_source == master then run operator where create_table=!create_table and update_tsd_info=!update_tsd_info and compress_json=!compress_file and compress_sql=!compress_sql and archive_json=!archive and archive_sql=!archive_sql and master_node=!ledger_conn and policy=!operator_id and threads=!operator_threads.int",
    "if $FORCE_DISABLE_ALL != true and !enable_aggregations == true then process !local_scripts/sample-scripts/aggregation.al",
    "if $FORCE_DISABLE_ALL != true and !enable_mqtt == true then process !local_scripts/data-generator/data_generator.al",
    "if $FORCE_DISABLE_ALL != true and !enable_video_streaming == true then process !local_scripts/southbound-video-streaming/video_ai.al",
    "if !node_type == operator and $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/configure_dbms_monitoring.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_node_monitoring.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_syslog_monitoring.al",
    "if $FORCE_DISABLE_ALL != true then process !local_scripts/southbound-monitoring/schedule_docker_monitoring.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_local_script == true    then process !local_scripts/node-deployment/local_script.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_mqtt_clients == true then process !local_scripts/node-deployment/mqtt_clients.al",
    "if $FORCE_DISABLE_ALL != true and !deploy_external_script == true then process !local_scripts/node-deployment/external_services.al"
]>

:publish-policy:
set is_config = true
process !local_scripts/node-deployment/policies/publish_policy.al
if !error_code == 1 then goto sign-policy-error
if !error_code == 2 then goto prepare-policy-error
if !error_code == 3 then goto declare-policy-error


set create_config = true
if not !config_id then  config_id  = from !new_policy bring [*][id]

goto check-policy

:config-policy:
on error goto config-policy-error
config from policy where id = !config_id

:end-script:
end script


:sign-policy-error:
print "Failed to sign config policy"
goto end-script

:prepare-policy-error:
print "Failed to prepare member config policy for publishing on blockchain"
goto end-script

:declare-policy-error:
print "Failed to declare config policy on blockchain"
goto end-script

:config-policy-error: 
print "Failed to execute config policy"
goto end-script
