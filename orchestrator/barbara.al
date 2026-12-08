#-----------------------------------------------------------------------------------------------------------------------
# Script to deploy a policy of type orchestrator (Barbara)
#
# ---- Sample Policy ---
# {'orchestrator' : {
#       'type' : 'barbara',
#       'company' : 'My Company',
#       'barbara' : '<BARBARA_ID>'
# }}
# ---- Sample Policy ---
#
# Failures here are soft (end-script) so the node keeps deploying without the orchestrator policy;
# sign / prepare failures still stop all scripts.
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/policies/barbara.al

on error ignore

:set-debug:
if !enable_debug == true then set debug on

:set-configs:
create_policy = false
policy_check_err3 = false

if not $BARBARA_ID then goto missing-id-error
barbara_id = $BARBARA_ID

# not used in this script - kept for other scripts that read it
if $BBR_COMMON_NETWORK then bbr_common_network = $BBR_COMMON_NETWORK

:check-policy:
<is_policy = blockchain get orchestrator where
    type = "barbara" and
    company = !company_name and
    barbara = !barbara_id
>

if !is_policy then goto end-script
if !policy_check_err3 == true then goto declare-policy-error
if !create_policy == true then goto create-error

:define-policy:
<new_policy={
   "orchestrator": {
      "type": "barbara",
      "company": !company_name,
      "barbara": !barbara_id
}}>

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

:missing-id-error:
print "BARBARA_ID is not set - skipping barbara orchestrator policy"
goto end-script

:create-error:
print "Failed to locate barbara orchestrator policy after publishing it"
goto end-script

:sign-policy-error:
print "Failed to sign barbara orchestrator policy"
goto terminate-scripts

:prepare-policy-error:
print "Failed to prepare barbara orchestrator policy for publishing on blockchain"
goto terminate-scripts

:declare-policy-error:
print "Failed to declare barbara orchestrator policy on blockchain"
goto end-script

:policy-error:
print "Failed to publish barbara orchestrator policy for an unknown reason"
goto end-script
