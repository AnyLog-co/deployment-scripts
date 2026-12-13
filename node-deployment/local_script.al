#----------------------------------------------------------------------------------------------------------------------#
# PecanRidge OPC-UA connection
#   Server   : opc.tcp://pecanridge.proveit.services:4840
#   Root node: ns=2;s=PecanRidge
#   Security : Basic256Sha256 / SignAndEncrypt + username/password
#
# :process:
# 1. Tags   - get opcua struct ... format = policy     -> pecanridge_tags.al   -> process
# 2. Client - get opcua struct ... format = run_client -> pecanridge_client.al -> process
#             (the generated file holds a "run plc client where type = opcua ..." command)
#
# :before the first run:
#   - Create the client certificate:   bash /app/anylog-init/opcua_cert.sh
#   - Set opcua_password below (or set it in the node config and delete that line)
#   - If the server rejects the certificate as untrusted, ask the PecanRidge admin to approve it
#
# Generated files are reused on the next run. Delete them to regenerate.
#----------------------------------------------------------------------------------------------------------------------#
# process !local_scripts/southbound-industrial-opcua/pecanridge_opcua.al

set debug on
on error ignore

opcua_url = "opc.tcp://pecanridge.proveit.services:4840"
opcua_node = "ns=2;s=PecanRidge"
opcua_name = pecanridge
opcua_dbms = mydb
opcua_frequency = 3

opcua_username = i_yo4dbuagf1
opcua_password = REPLACE_WITH_PASSWORD

opcua_security_policy = Basic256Sha256
opcua_security_method = SignAndEncrypt
opcua_public_cert = /app/AnyLog-Network/data/opcua/client_cert.pem
opcua_private_cert = /app/AnyLog-Network/data/opcua/client_key.pem

opcua_dir = !local_scripts/southbound-industrial-opcua
file_opcua_tags = pecanridge_tags.al
file_opcua_client = pecanridge_client.al

#----------------------------------------------------------------------------------------------------------------------#
# Checks
#----------------------------------------------------------------------------------------------------------------------#
if !opcua_password == REPLACE_WITH_PASSWORD then goto missing-password

is_file = file test !opcua_public_cert
if !is_file == false then goto missing-cert
is_file = file test !opcua_private_cert
if !is_file == false then goto missing-cert

#----------------------------------------------------------------------------------------------------------------------#
# 1. Tags (policies)
#----------------------------------------------------------------------------------------------------------------------#
:define-tags:
on error goto define-tags-err
is_file = file test !opcua_dir/!file_opcua_tags
if !is_file == true then goto process-tags

<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    security_policy = !opcua_security_policy and
    security_method = !opcua_security_method and
    public_cert = !opcua_public_cert and
    private_cert = !opcua_private_cert and
    dbms = !opcua_dbms and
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

<get opcua struct where
    url = !opcua_url and
    node = !opcua_node and
    user = !opcua_username and
    password = !opcua_password and
    security_policy = !opcua_security_policy and
    security_method = !opcua_security_method and
    public_cert = !opcua_public_cert and
    private_cert = !opcua_private_cert and
    dbms = !opcua_dbms and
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
:missing-password:
echo "PecanRidge OPC-UA: set opcua_password in this script or the node config - cannot continue"
goto end-script

:missing-cert:
echo "PecanRidge OPC-UA: client certificate not found - run: bash /app/anylog-init/opcua_cert.sh"
goto end-script

:define-tags-err:
echo "PecanRidge OPC-UA: failed to generate tag policies (see: get error log)"
goto end-script

:process-tags-err:
echo "PecanRidge OPC-UA: failed to process !opcua_dir/!file_opcua_tags (see: get error log)"
goto end-script

:declare-client-err:
echo "PecanRidge OPC-UA: failed to generate the client command (see: get error log)"
goto end-script

:process-client-err:
echo "PecanRidge OPC-UA: failed to start the client from !opcua_dir/!file_opcua_client (see: get error log)"
goto end-script

:missing-file-tags:
echo "PecanRidge OPC-UA: !opcua_dir/!file_opcua_tags was not created - cannot continue"
goto end-script

:missing-file-client:
echo "PecanRidge OPC-UA: !opcua_dir/!file_opcua_client was not created - cannot continue"
goto end-script
