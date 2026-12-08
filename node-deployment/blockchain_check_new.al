#----------------------------------------------------------------------------------------------------------------------#
# Wait until the first ledger copy from the master is merged into the local ledger
#   --> called by connect_blockchain.al right after "run blockchain sync", on nodes that sync from a master
#       (not on master / master-operator / master-publisher, which hold the ledger themselves)
#   --> the signal is the policy count: a new node holds only its own config policy (published by config_policy.al),
#       a node with a ledger copy holds more. This works with any ledger node, including master-operator and
#       master-publisher, which publish no master policy
#   --> restart: the copy on the volume is already loaded, so the script returns at once
#   --> new node: "wait for sync" returns at the first merge (typically ~5 seconds) and doesn't force an extra sync
#       ("blockchain wait" forces one when its first check misses)
#   --> on timeout, startup continues (policy lookups may then miss)
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/blockchain_check_new.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

row_count = 0

if !blockchain_source != master then goto missing-logic

:check-ledger:
on error goto check-ledger-err
if !blockchain_source == master then
do results = run client (!ledger_conn) sql blockchain format=json and stat=false "SELECT COUNT(*) AS row_count FROM ledger"
do row_count = from !response bring [Query][0][row_count]

if !row_count == 0 then goto end-script

:blockchain-sync:
on error goto blockchain-sync-err
run blockchain sync
blockchain reload metadata


:end-script:
end script

:missing-logic:
echo "Unsupported check logic for non-master source"
goto end-script

:check-ledger-err:
echo "Failed to check row count from ledger "
goto end-script

:blockchain-sync-err:
echo "Failed to sync blockchain"
goto end-script
