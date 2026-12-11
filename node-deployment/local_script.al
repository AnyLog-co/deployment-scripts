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
<run msg client where
    broker=pecanridge.proveit.services and port=8883 and tls=true and
    user=i_cbkxsdkkds and password=Dib1WL7w4REiDJ7hUzF3xTrQ and
    master_node=!ledger_conn and log=false and
    topic=(
        name="vf/PecanRidge/#" and
        dbms=!default_dbms and
        auto_uns=true and
        table_name_as_topic=true
    )>