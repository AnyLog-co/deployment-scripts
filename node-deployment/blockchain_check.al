#----------------------------------------------------------------------------------------------------------------------#
# Wait until the first ledger copy from the master is merged into the local ledger
#   --> called by connect_blockchain.al right after "run blockchain sync", on nodes that sync from a master
#       (not on master / master-operator / master-publisher, which hold the ledger themselves)
#   --> the master policy is the signal: only the master's copy has it, a non-master node never creates one
#   --> "blockchain get *" can't be the signal: this node's own config policy is already in the local ledger
#   --> blockchain wait checks the local ledger at once, then forces a sync and re-checks every 5 seconds,
#       up to the sync interval + 15 seconds
#   --> restart: returns at once (the copy on the volume is already loaded). New node: typically ~5 seconds
#   --> on timeout, startup continues (policy lookups may then miss)
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/blockchain_check.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

:wait-for-ledger:
on error goto ledger-timeout
blockchain wait where command = "blockchain get master"

:end-script:
end script

:ledger-timeout:
print "No ledger copy from the master at !ledger_conn yet: continuing, policy lookups may miss"
goto end-script
