#-----------------------------------------------------------------------------------------------------------------------
# Decide whether this node is the main operator of its cluster (sets is_main = true / false)
#
# Rule: the first operator policy declared on the cluster is the main operator.
#   - Before this node's operator policy exists: no operators on the cluster -> this node will be first -> main
#   - After this node's operator policy exists:  main only if the first operator on the cluster is this node
#
# Because the rule holds in both phases, call it twice:
#   1. right after cluster_policy.al        (early guess, for anything that needs is_main before the operator policy)
#   2. right after the operator policy is published (confirmation - catches two operators racing to be first)
#
# Requires: cluster_id (from cluster_policy.al), node_name
# Assumes:  "bring.first" returns policies in ledger (declaration) order
#-----------------------------------------------------------------------------------------------------------------------
# process !local_scripts/node-deployment/policies/define_main_operator.al

on error ignore
:set-debug:
if !enable_debug == true then set debug on

if !node_type != operator then goto end-script
if not !cluster_id then goto missing-cluster-error

is_main = false
first_operator = ""

first_operator = blockchain get operator where cluster = !cluster_id bring.first [*][name]

# no operators yet -> this node will be the first one
if not !first_operator then is_main = true
# operators exist -> main only if the first one is this node
if !first_operator == !node_name then is_main = true

goto end-script

:end-script:
end script

:missing-cluster-error:
print "Cannot define main operator - cluster_id is not set (run cluster_policy.al first)"
goto end-script
