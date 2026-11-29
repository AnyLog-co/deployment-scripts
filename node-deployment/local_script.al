#-----------------------------------------------------------------------------------------------------------------------
# The following file is intended as a placeholder for user implemented code. The file is automatically called by master,
# operator, publisher, query or single_node (operator / publisher) files. If not is written then nothing runs.
#
# Sample commands could include things like;
#   * complicated MQTT calls
#   * Kafka requests
#   * non-standard schedule processes, such as recording disk usage and automated queries
#
# Documentation: https://github.com/AnyLog-co/documentation
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/local_script.al

<run msg client where broker = !mqtt_broker and port = !mqtt_port and
  user = anyloguser and password = "mqtt4AnyLog!" and
  log = false and
  topic = (
    name = power-plant and
    dbms = !default_dbms and
    table = pp_pm and
    column.timestamp.timestamp = "bring [timestamp]" and
    column.monitor_id      = (type = str   and value = "bring [monitor_id]") and
    column.a_current       = (type = int   and value = "bring [A_Current]") and
    column.a_n_voltage     = (type = int   and value = "bring [A_N_Voltage]") and
    column.b_current       = (type = int   and value = "bring [B_Current]") and
    column.b_n_voltage     = (type = int   and value = "bring [B_N_Voltage]") and
    column.c_current       = (type = int   and value = "bring [C_Current]") and
    column.c_n_voltage     = (type = int   and value = "bring [C_N_Voltage]") and
    column.commsstatus     = (type = bool  and value = "bring [CommsStatus]") and
    column.energymultiplier= (type = int   and value = "bring [EnergyMultiplier]") and
    column.frequency       = (type = int   and value = "bring [Frequency]") and
    column.powerfactor     = (type = int   and value = "bring [PowerFactor]") and
    column.reactivepower   = (type = int   and value = "bring [ReactivePower]") and
    column.realpower       = (type = int   and value = "bring [RealPower]")
  ) and
  topic = (
    name = power-plant-pv and
    dbms = !default_dbms and
    table = pv and
    column.timestamp.timestamp = "bring [timestamp]" and
    column.monitor_id = (type = str   and value = "bring [monitor_id]") and
    column.pv         = (type = float and value = "bring [PV]")
  )
>