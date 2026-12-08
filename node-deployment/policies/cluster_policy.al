#-----------------------------------------------------------------------------------------------------------------------
# Script to deploy a policy of type cluster
#
# ---- Sample Policy ---
# {'cluster' : {
#       'name' : 'litsanleandro-cluster1',
#       'company' : 'Lit San Leandro',
#       'id' : '0015392622f3eaac70eafa4311fc2338',
#       'date' : '2022-06-04T22:47:48.479532Z',
#       'status' : 'active',
#       'ledger' : 'global'
# }}
# ---- Sample Policy ---
#
# Flow:
#   - cluster_id given   -> look it up by ID (waits once for blockchain sync)
#   - cluster_name given -> look it up by company + name; create + publish it if missing
#   - neither given      -> error
#
# Output: cluster_id / cluster_name. Main-operator selection (is_main) lives in define_main_operator.al
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/policies/cluster_policy.al

on error ignore
:set-debug:
if !enable_debug == true then set debug on

if !node_type != operator then goto end-script

create_policy = false
policy_check_err3 = false
waited_for_cluster = false
tmp_cluster_name = ""

:check-policy:
if !cluster_id then goto check-by-id
if not !cluster_name then goto missing-params-error

# look up cluster by company + name
cluster_id = blockchain get cluster where company = !company_name and name = !cluster_name bring.first [*][id]
if !cluster_id then goto end-script

# cluster not found - decide whether to create it or fail
if !policy_check_err3 == true then goto declare-policy-error
if !create_policy == true then goto create-error
goto prep-policy

:check-by-id:
# look up cluster by user-provided ID
tmp_cluster_name = blockchain get cluster where id = !cluster_id bring.first [*][name]
if !tmp_cluster_name then
do cluster_name = !tmp_cluster_name
do goto end-script

:wait-for-cluster:
# wait once for the policy to sync, then give up (previously this could loop forever on a bad ID)
if !waited_for_cluster == true then goto declare-policy-error
waited_for_cluster = true
blockchain wait where id = !cluster_id
goto check-by-id

:prep-policy:
new_policy = create policy cluster with defaults where company=!company_name and name=!cluster_name

:publish-policy:
process !local_scripts/node-deployment/policies/publish_policy.al

if !error_code == 1 then goto sign-policy-error
if !error_code == 2 then goto prepare-policy-error
if !error_code == 3 then policy_check_err3 = true
if !error_code and !error_code != 0 and !error_code != 3 then goto policy-error

# re-check: next pass either finds the cluster or hits declare-policy-error / create-error (no republish loop)
set create_policy = true
goto check-policy

:end-script:
end script

:terminate-scripts:
exit scripts

:missing-params-error:
print "Failed to deploy cluster policy - neither cluster_name nor cluster_id is set"
goto terminate-scripts

:create-error:
print "Failed to locate cluster policy after publishing it"
goto terminate-scripts

:sign-policy-error:
print "Failed to sign cluster policy"
goto terminate-scripts

:prepare-policy-error:
print "Failed to prepare member cluster policy for publishing on blockchain"
goto terminate-scripts

:declare-policy-error:
print "Failed to declare cluster policy on blockchain"
goto terminate-scripts

:policy-error:
print "Failed to publish policy for an unknown reason"
goto terminate-scripts
