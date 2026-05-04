# setAzureSPN.sh

## Overview

`setAzureSPN.sh` ensures that the Azure service principal `spn-automation`
exists for the currently selected Azure subscription with the required roles.

If the service principal already exists, the script attempts to log in with
matching credentials from the current environment or from `spn-credentials.json`.
If it does not exist, the script creates it, writes the generated credentials to
`spn-credentials.json`, exports the Azure environment variables, and logs in
with the service principal.

## Requirements

- Azure CLI installed and available as `az`.
- `jq` installed and available as `jq`.
- You must already be logged in with `az login` before creating the SPN.
- The active Azure account must have permission to create service principals.
- The active Azure account must have permission to assign the required roles on
  the selected subscription.

## Roles Assigned

The script ensures the SPN has these roles at subscription scope:

- `Contributor`
- `Storage Blob Data Contributor`

## Usage

Run the script from the scripts directory:

```bash
source ./setAzureSPN.sh
```

Use `source` when you want the exported variables to stay available in the
current shell.

## Exported Variables

The script exports:

- `AZURE_CLIENT_ID`
- `AZURE_CLIENT_SECRET`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `AZURE_SPN_NAME`

## Credential File

When the SPN is created, credentials are written to:

```text
spn-credentials.json
```

This file contains sensitive information, including the client secret. Store it
securely and do not commit it to source control.

## Existing SPN Behavior

Azure does not allow an existing client secret to be read back from Azure AD.
If `spn-automation` already exists, this script can log in only when matching
credentials are available from:

- The current environment variables.
- A matching local `spn-credentials.json` file.

If neither source is available, the script exits with an error.

## Disclaimer

This script is provided by the AnkaCore Systems team as-is, without warranties
or guarantees of any kind. AnkaCore Systems and its contributors are not liable
for service interruptions, misconfiguration, security exposure, data loss,
billing charges, access changes, or any other damages resulting from the use,
failure, or modification of this script. Review and test this script in your
own environment before use.
