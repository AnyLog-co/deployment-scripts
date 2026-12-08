#----------------------------------------------------------------------------------------------------------------------#
# Run `blockchain sync` if row_count >= 1 - meaning blockchain (database) is not empty.
# Otherwise, assume first node and start from scratch. This will overcome the potential issue of falsely checking the
# a pre-existing blockchain file.
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/blockchain_check_new.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

set response  = ""
set row_count = ""

if !blockchain_source != master then goto missing-logic

:check-ledger:
on error goto check-ledger-err
if !blockchain_source == master then response = run client (!ledger_conn) sql blockchain format=json and stat=false "SELECT COUNT(*) AS row_count FROM ledger"
if !response then row_count = from !response bring [Query][0][row_count]


if !row_count.int == 0 then goto end-script

:blockchain-sync:
on error goto blockchain-sync-err
run blockchain sync
blockchain reload metadata


:end-script:
if !enable_debug == true then set debug off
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
