# setAzureIP.sh

## Overview

`setAzureIP.sh` updates an Azure Storage Account firewall/network rule so the
current public IPv4 address of the machine running the script is allowed.

The script detects the current public IPv4 address, removes the previously saved
IP rule if the IP changed, adds the current IP rule, and writes the current IP
to a local state file.

## Requirements

- Azure CLI installed and available as `az`.
- `curl` installed and available as `curl`.
- You must already be logged in with `az login` or authenticated with a service
  principal.
- The active Azure identity must have permission to update network rules on the
  target Storage Account.
- Resource group and storage account name must be provided as parameters.

## Usage

```bash
./setAzureIP.sh <resource-group> <storage-account>
```

Example:

```bash
./setAzureIP.sh my-resource-group mystorageaccount
```

## Using The SPN From setAzureSPN.sh

To use the service principal created by `setAzureSPN.sh`, source that script
first so the Azure SPN environment variables are available:

```bash
source ./setAzureSPN.sh
./setAzureIP.sh <resource-group> <storage-account>
```

When SPN variables are present, `setAzureIP.sh` verifies that `AZURE_CLIENT_ID`
matches the Azure AD service principal named by `AZURE_SPN_NAME`. If verified,
the script asks whether to log in with the SPN or continue with the current
Azure CLI account.

## State File

The last known public IP is stored in:

```text
$HOME/.azure_last_ip
```

If the state file does not exist, the script treats it as a first run, adds the
current public IP, and creates the state file.

If the IP has not changed, the script still ensures that the current IP is
allowed in Azure.

## Azure Resource Updated

This script updates Azure Storage Account firewall/network rules using:

```bash
az storage account network-rule add
az storage account network-rule remove
```

It does not update a Network Security Group.

## Disclaimer

This script is provided by the AnkaCore Systems team as-is, without warranties
or guarantees of any kind. AnkaCore Systems and its contributors are not liable
for service interruptions, misconfiguration, security exposure, data loss,
billing charges, access changes, or any other damages resulting from the use,
failure, or modification of this script. Review and test this script in your
own environment before use.
