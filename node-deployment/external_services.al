#----------------------------------------------------------------------------------------------------------------------#
# Start scripts of external repos; run once deployment is done.
# Template: /app/anylog-init/external_services.al -> copied to !local_scripts/node-deployment/ on every start
# :logic:
#   1. configs - any JSON / YAML file in /appconfig, e.g. /appconfig/repos.json:
#           {"git": {
#               "repo1": {"URL": "https://github.com/user/repo1", "auth": "user:pass", "branch": "main",
#                         "repo_name": "myrepo1", "start": "main.al"},
#               "repo2": {"URL": "https://github.com/user/repo2", "auth": "<token>", "branch": "os-dev",
#                         "repo_name": "", "start": "deploy/start.al"}
#           }}
#       URL required; auth ("user:pass" or token, https only), branch (default: repo default),
#       repo_name (default: from URL) and start are optional.
#       start: absolute, relative to !anylog_path (myrepo1/main.al) or to the repo (main.al)
#       Or keep a repo with the settings it uses (a "service"); see the README:
#           {"mqtt": {"repo": {"URL": "https://github.com/user/mqtt", "start": "main.al"},
#                     "cred": {"MQTT_USER": "u", "MQTT_PASSWD": "p"},
#                     "enterprise_a": {"topic": "a/#"}, "enterprise_b": {"topic": "b/#"}}}
#       -> per entry: `topic = $ENTERPRISE_A_TOPIC` ... then `process /app/mqtt/main.al`
#       "skip": true in an entry: cloned and variables exported, but not listed here (not run)
#   1b. In env configs enable `DEPLOY_EXTERNAL_SCRIPT=true`
#   2. read_configs.sh -> convert_json2env.py / convert_yaml2env.py export the group as GIT (JSON)
#   3. deploy_anylog.sh copies this file into deployment-scripts, then clone_repo.sh clones each
#      repo into /app/<repo_name> and adds `process /app/myrepo1/main.al` lines below
#   4. once deployment is done run it
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/node-deployment/external_services.al

