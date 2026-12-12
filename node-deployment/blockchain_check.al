#----------------------------------------------------------------------------------------------------------------------#
# Wait until the first ledger copy from the master is merged into the local ledger
#   --> called by connect_blockchain.al right after it starts the synchronizer ("run blockchain sync where source = master ..."),
#       on nodes that sync from a master (not on master / master-operator / master-publisher, which hold the ledger themselves)
#   --> the signal is the policy count: a new node holds only its own config policy (published by config_policy.al),
#       a node with a ledger copy holds more. This works with any ledger node, including master-operator and
#       master-publisher, which publish no master policy
#   --> restart: the copy on the volume is already loaded, so the script returns at once
#   --> new node: the synchronizer sends its first request as soon as it starts, whatever the sync interval.
#       "wait for sync" returns as soon as that copy is merged (about 1 second in tests) and doesn't force a sync
#   --> no copy within 15 seconds (request lost, master busy or briefly down): "run blockchain sync" signals the running
#       synchronizer to ask the master again now rather than after a full sync interval. Up to 5 tries (about 75 seconds
#       in all), so a lost request is recovered with any sync interval
#   --> the count after each wait never sees a half-merged ledger: the merge holds the ledger write lock and
#       "blockchain get" takes the read lock
#   --> on timeout, startup continues (policy lookups may then miss)
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/blockchain_check.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

:check-ledger:
policy_count = blockchain get * bring.count
if !policy_count.int > 1 then goto end-script
ledger_sync_attempt = 1

:wait-for-ledger:
# 15 seconds between requests also stays clear of the master's 5-second hold-back on a repeated request
wait 15 for sync
policy_count = blockchain get * bring.count
if !policy_count.int > 1 then goto end-script

:retry-sync:
if !ledger_sync_attempt.int >= 5 then goto ledger-timeout
ledger_sync_next = python int(!ledger_sync_attempt) + 1
if not !ledger_sync_next then goto ledger-timeout
ledger_sync_attempt = !ledger_sync_next
run blockchain sync
goto wait-for-ledger

:ledger-timeout:
print "No ledger copy from the master at " !ledger_conn " after 5 tries: continuing, policy lookups may miss"

:end-script:
end script
