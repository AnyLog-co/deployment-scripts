#----------------------------------------------------------------------------------------------------------------------#
# Main for running OPC-UA service
# :process:
# 1. define tags   - get opcua struct ... format = policy      -> <name>_tags.al   -> process
# 2. declare client - get opcua struct ... format = run_client -> <name>_client.al -> process
#    (the generated file holds a "run plc client where type = opcua ..." command)
#
# :variables:
#   opcua_url              - required, e.g. "opc.tcp://pecanridge.proveit.services:4840"
#   opcua_node             - required, root node, e.g. "ns=2;s=PecanRidge"
#   opcua_name             - optional, client name and file prefix (default: derived from the URL)
#   opcua_frequency        - optional, seconds or "N hz" (default: 1)
#   opcua_username         - optional
#   opcua_password         - optional
#   opcua_security_policy  - optional, Basic256Sha256 | Aes128Sha256RsaOaep | Aes256Sha256RsaPss
#   opcua_security_method  - optional, Sign | SignAndEncrypt (default when a policy is set: SignAndEncrypt)
#   opcua_public_cert      - optional (default: /app/AnyLog-Network/data/opcua/client_cert.pem)
#   opcua_private_cert     - optional (default: /app/AnyLog-Network/data/opcua/client_key.pem)
#   Create the certificate pair with: bash /app/anylog-init/opcua_cert.sh
#
# Security is used together with user/password (the common case, e.g. PecanRidge).
# Generated files are kept and reused on the next run; delete them to regenerate.
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/southbound-industrial-opcua/opcua_connection.al

set debug on

on error ignore

if not !opcua_url then goto missing-params
if not !opcua_node then goto missing-params
if not !opcua_frequency then opcua_frequency = 1

opcua_dir = !local_scripts/southbound-industrial-opcua

if not !opcua_name then opcua_name = python !opcua_url.strip().split("//")[-1].split("/")[0].replace(".", "_").replace(":", "_")
file_prefix = python !opcua_name.strip().replace(" ", "_").replace("-", "_")
file_opcua_tags = !file_prefix + _tags.al
file_opcua_client = !file_prefix + _client.al

# Security: enabled when a security policy is set
opcua_mode = none
if !opcua_username or !opcua_password then opcua_mode = auth
if not !opcua_security_policy then goto define-tags
if not !opcua_security_method then opcua_security_method = SignAndEncrypt
if not !opcua_public_cert then opcua_public_cert = /app/AnyLog-Network/data/opcua/client_cert.pem
if not !opcua_private_cert then opcua_private_cert = /app/AnyLog-Network/data/opcua/client_key.pem
opcua_mode = secure

#----------------------------------------------------------------------------------------------------------------------#
# 1. Tags (policies)
#----------------------------------------------------------------------------------------------------------------------#
:define-tags:
on error goto define-tags-err
is_file = file test !opcua_dir/!file_opcua_tags
if !is_file == true then goto process-tags
if !opcua_mode == secure then goto define-tags-secure
if !opcua_mode == auth then goto define-tags-auth

<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    dbms = !default_dbms and
    format = policy and
    schema = true and
    class = variable and
    target = "local = true and master = !ledger_conn" and
    output = !opcua_dir/!file_opcua_tags>
goto process-tags

:define-tags-auth:
<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    dbms = !default_dbms and
    format = policy and
    schema = true and
    class = variable and
    target = "local = true and master = !ledger_conn" and
    output = !opcua_dir/!file_opcua_tags>
goto process-tags

:define-tags-secure:
<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    security_policy = !opcua_security_policy and
    security_method = !opcua_security_method and
    public_cert = !opcua_public_cert and
    private_cert = !opcua_private_cert and
    dbms = !default_dbms and
    format = policy and
    schema = true and
    class = variable and
    target = "local = true and master = !ledger_conn" and
    output = !opcua_dir/!file_opcua_tags>

:process-tags:
on error goto process-tags-err
is_file = file test !opcua_dir/!file_opcua_tags
if !is_file == false then goto missing-file-tags
process !opcua_dir/!file_opcua_tags

#----------------------------------------------------------------------------------------------------------------------#
# 2. Client (run plc client where type = opcua ...)
#----------------------------------------------------------------------------------------------------------------------#
:declare-client:
on error goto declare-client-err
is_file = file test !opcua_dir/!file_opcua_client
if !is_file == true then goto process-client
if !opcua_mode == secure then goto declare-client-secure
if !opcua_mode == auth then goto declare-client-auth

<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    dbms = !default_dbms and
    frequency = !opcua_frequency and
    format = run_client and
    class = variable and
    name = !opcua_name and
    output = !opcua_dir/!file_opcua_client>
goto process-client

:declare-client-auth:
<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    dbms = !default_dbms and
    frequency = !opcua_frequency and
    format = run_client and
    class = variable and
    name = !opcua_name and
    output = !opcua_dir/!file_opcua_client>
goto process-client

:declare-client-secure:
<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    security_policy = !opcua_security_policy and
    security_method = !opcua_security_method and
    public_cert = !opcua_public_cert and
    private_cert = !opcua_private_cert and
    dbms = !default_dbms and
    frequency = !opcua_frequency and
    format = run_client and
    class = variable and
    name = !opcua_name and
    output = !opcua_dir/!file_opcua_client>

:process-client:
on error goto process-client-err
is_file = file test !opcua_dir/!file_opcua_client
if !is_file == false then goto missing-file-client
process !opcua_dir/!file_opcua_client

:end-script:
end-script

#----------------------------------------------------------------------------------------------------------------------#
# Errors
#----------------------------------------------------------------------------------------------------------------------#
:missing-params:
echo "OPC-UA: opcua_url and opcua_node must be set - cannot continue"
goto end-script

:define-tags-err:
echo "OPC-UA: failed to generate tag policies from !opcua_url (see: get error log)"
goto end-script

:process-tags-err:
echo "OPC-UA: failed to process !opcua_dir/!file_opcua_tags (see: get error log)"
goto end-script

:declare-client-err:
echo "OPC-UA: failed to generate the client command from !opcua_url (see: get error log)"
goto end-script

:process-client-err:
echo "OPC-UA: failed to start the client from !opcua_dir/!file_opcua_client (see: get error log)"
goto end-script

:missing-file-tags:
echo "OPC-UA: !opcua_dir/!file_opcua_tags was not created - cannot continue"
goto end-script

:missing-file-client:
echo "OPC-UA: !opcua_dir/!file_opcua_client was not created - cannot continue"
goto end-script
