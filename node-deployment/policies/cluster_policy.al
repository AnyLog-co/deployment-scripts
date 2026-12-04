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
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/policies/cluster_policy.al

on error ignore
:set-debug:
if !enable_debug == true then set debug on

if !node_type != operator then goto end-script

set create_policy = false

:check-policy:

if !cluster_id then goto check-primary
else if !cluster_name then is_cluster = blockchain get cluster where name=!cluster_name and company=!company_name bring.first

if !is_cluster then cluster_id = from !is_cluster bring [*][id]

:check-primary:
set debug on
if !is_main then goto check-id
if !cluster_id then is_operator = blockchain get operator where cluster = !cluster_id
if not !operator_count then is_main = true
else is_main = from !is_operator bring [*][main]
set debug off

:check-id:
if !cluster_id then goto end-script

:prep-policy:
on error ignore
new_policy = create policy cluster with defaults where company=!company_name and name=!cluster_name

:publish-policy:

set is_node_policy = true
process !local_scripts/node-deployment/policies/publish_policy.al
if !error_code == 1 then goto sign-policy-error
if !error_code == 2 then goto prepare-policy-error
if !error_code == 3 then goto declare-policy-error
set create_policy = true
set is_node_policy = false

goto check-policy

:end-script:
end script

:terminate-scripts:
exit scripts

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
