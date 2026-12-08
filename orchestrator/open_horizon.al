#-----------------------------------------------------------------------------------------------------------------------
# Script to deploy a policy of type hzn (Open Horizon)
#
# The policy is looked up by node_id (+ org when set). node_id is the same value that gets written into the
# policy, so the post-publish check always finds what was just published and restarts don't create duplicates.
#
# Failures here are soft (end-script) so the node keeps deploying without the hzn policy;
# sign / prepare failures still stop all scripts.
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/policies/open_horizon.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

:set-configs:
create_policy = false
policy_check_err3 = false
hzn_node_id = ""

if $HZN_DEVICE_ID then hzn_node_id = $HZN_DEVICE_ID
else if $HZN_NODE_ID then hzn_node_id = $HZN_NODE_ID
else goto end-script

:check-policy:
if $HZN_ORGANIZATION then is_policy = blockchain get hzn where node_id = !hzn_node_id and org = $HZN_ORGANIZATION
else is_policy = blockchain get hzn where node_id = !hzn_node_id

if !is_policy then goto end-script
if !policy_check_err3 == true then goto declare-policy-error
if !create_policy == true then goto create-error

:create-policy:
set new_policy = ""
set policy new_policy [hzn] = {}
set policy new_policy [hzn][node_id] = !hzn_node_id

if $HZN_ORGANIZATION then set policy new_policy [hzn][org] = $HZN_ORGANIZATION
if $HZN_EXCHANGE_URL then set policy new_policy [hzn][url] = $HZN_EXCHANGE_URL
if $HZN_HOST_IPS then set policy new_policy [hzn][ips] = $HZN_HOST_IPS
if $HZN_ARCH then set policy new_policy [hzn][arch] = $HZN_ARCH
if $HZN_HARDWAREID then set policy new_policy [hzn][hardware] = $HZN_HARDWAREID

# write privileged as a boolean whether it is true or false (previously false was never written)
set is_privileged = ""
if $HZN_PRIVILEGED and $HZN_PRIVILEGED == true then set is_privileged = true
if $HZN_PRIVILEGED and $HZN_PRIVILEGED == false then set is_privileged = false
if !is_privileged == true then set policy new_policy [hzn][privileged] = !is_privileged.bool
if !is_privileged == false then set policy new_policy [hzn][privileged] = !is_privileged.bool

if $HZN_PATTERN then set policy new_policy [hzn][pattern] = $HZN_PATTERN

:publish-policy:
process !local_scripts/node-deployment/policies/publish_policy.al
if !error_code == 1 then goto sign-policy-error
if !error_code == 2 then goto prepare-policy-error
if !error_code == 3 then policy_check_err3 = true
if !error_code and !error_code != 0 and !error_code != 3 then goto policy-error

set create_policy = true
goto check-policy

:end-script:
end script

:terminate-scripts:
exit scripts

:create-error:
print "Failed to locate hzn policy after publishing it"
goto end-script

:sign-policy-error:
print "Failed to sign hzn policy"
goto terminate-scripts

:prepare-policy-error:
print "Failed to prepare hzn policy for publishing on blockchain"
goto terminate-scripts

:declare-policy-error:
print "Failed to declare hzn policy on blockchain"
goto end-script

:policy-error:
print "Failed to publish hzn policy for an unknown reason"
goto end-script
