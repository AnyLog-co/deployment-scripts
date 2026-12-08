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
# process !local_scripts/node-deployment/blockchain_check.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

:check-ledger:
policy_count = blockchain get * bring.count
if !policy_count.int > 1 then goto end-script

:wait-for-ledger:
# The first sync request goes out when the sync starts; 75 seconds also covers one retry at a 60-second sync interval
sync_wait = python !blockchain_sync.split(" ")[0]
total_wait = python !sync_wait.int + 5
wait 75 for sync

# The merge counter goes up just before the merged ledger is loaded in memory: re-check once after a short pause
policy_count = blockchain get * bring.count
if !policy_count.int > 1 then goto end-script
wait 2
policy_count = blockchain get * bring.count
if !policy_count.int > 1 then goto end-script

:ledger-timeout:
print "No ledger copy from the master at !ledger_conn yet: continuing, policy lookups may miss"

:end-script:
end script
