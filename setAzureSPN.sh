#!/bin/bash
#
# AnkaCore Systems - Azure Service Principal Setup Script
#
# Purpose:
#   Ensures an Azure service principal named "spn-automation" exists with the
#   Contributor and Storage Blob Data Contributor roles scoped to the currently
#   selected Azure subscription.
#   If it already exists, the script logs in with it when credentials are
#   available. If it does not exist, the script creates it, writes the
#   generated credentials to spn-credentials.json, exports them as Azure
#   environment variables, and logs in with the service principal.
#
# Required information and tools:
#   - Azure CLI must be installed and available as "az".
#   - jq must be installed and available as "jq".
#   - You must already be logged in with "az login".
#   - The active Azure account must have permission to create service
#     principals and assign the Contributor and Storage Blob Data Contributor
#     roles on the subscription.
#   - The active Azure subscription is taken from:
#       az account show --query id -o tsv
#
# Security notice:
#   spn-credentials.json contains sensitive credentials, including the
#   client secret. Store it securely, do not commit it to source control,
#   and rotate the credential if it is exposed.
#
# Disclaimer:
#   This script is provided by the AnkaCore Systems team as-is, without
#   warranties or guarantees of any kind. AnkaCore Systems and its
#   contributors are not liable for service interruptions, misconfiguration,
#   security exposure, data loss, billing charges, access changes, or any
#   other damages resulting from the use, failure, or modification of this
#   script. Review and test this script in your own environment before use.

set -euo pipefail

# set critical variables
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
AZURE_SPN_NAME="spn-automation"
SPN_CREDENTIALS_FILE="spn-credentials.json"
ENV_AZURE_CLIENT_ID="${AZURE_CLIENT_ID:-}"
ENV_AZURE_CLIENT_SECRET="${AZURE_CLIENT_SECRET:-}"
ENV_AZURE_TENANT_ID="${AZURE_TENANT_ID:-}"
ENV_AZURE_SUBSCRIPTION_ID="${AZURE_SUBSCRIPTION_ID:-}"
EXISTING_CLIENT_ID="$(az ad sp list \
  --display-name "$AZURE_SPN_NAME" \
  --query "[0].appId" \
  -o tsv 2>/dev/null || true)"

if [[ -n "$EXISTING_CLIENT_ID" ]]; then
  echo "SPN already exists: $AZURE_SPN_NAME"

  if [[ "$ENV_AZURE_CLIENT_ID" == "$EXISTING_CLIENT_ID" && -n "$ENV_AZURE_CLIENT_SECRET" && -n "$ENV_AZURE_TENANT_ID" ]]; then
    export AZURE_CLIENT_ID="$ENV_AZURE_CLIENT_ID"
    export AZURE_CLIENT_SECRET="$ENV_AZURE_CLIENT_SECRET"
    export AZURE_TENANT_ID="$ENV_AZURE_TENANT_ID"
    export AZURE_SUBSCRIPTION_ID="${ENV_AZURE_SUBSCRIPTION_ID:-$SUBSCRIPTION_ID}"
  elif [[ -f "$SPN_CREDENTIALS_FILE" && "$(jq -r '.clientId' "$SPN_CREDENTIALS_FILE")" == "$EXISTING_CLIENT_ID" ]]; then
    export AZURE_CLIENT_ID="$(jq -r '.clientId' "$SPN_CREDENTIALS_FILE")"
    export AZURE_CLIENT_SECRET="$(jq -r '.clientSecret' "$SPN_CREDENTIALS_FILE")"
    export AZURE_TENANT_ID="$(jq -r '.tenantId' "$SPN_CREDENTIALS_FILE")"
    export AZURE_SUBSCRIPTION_ID="$(jq -r '.subscriptionId' "$SPN_CREDENTIALS_FILE")"
  else
    echo "SPN exists, but no matching credentials are available to log in."
    echo "Run this script from a shell that has the correct AZURE_CLIENT_SECRET exported,"
    echo "or recreate/reset the SPN credentials."
    exit 1
  fi
else
  echo "SPN does not exist. Creating: $AZURE_SPN_NAME"

  # set SPN variables
  az ad sp create-for-rbac \
    --name "$AZURE_SPN_NAME" \
    --role Contributor \
    --scopes /subscriptions/$SUBSCRIPTION_ID \
    --sdk-auth > "$SPN_CREDENTIALS_FILE"

  # export SPN credentials to environment variables
  export AZURE_CLIENT_ID=$(jq -r '.clientId' "$SPN_CREDENTIALS_FILE")
  export AZURE_CLIENT_SECRET=$(jq -r '.clientSecret' "$SPN_CREDENTIALS_FILE")
  export AZURE_TENANT_ID=$(jq -r '.tenantId' "$SPN_CREDENTIALS_FILE")
  export AZURE_SUBSCRIPTION_ID=$SUBSCRIPTION_ID
fi

export AZURE_SPN_NAME

az role assignment create \
  --assignee "$AZURE_CLIENT_ID" \
  --role "Storage Blob Data Contributor" \
  --scope /subscriptions/$SUBSCRIPTION_ID >/dev/null || true

az login --service-principal \
  --username "$AZURE_CLIENT_ID" \
  --password "$AZURE_CLIENT_SECRET" \
  --tenant "$AZURE_TENANT_ID" >/dev/null

az account set --subscription "$AZURE_SUBSCRIPTION_ID"

echo "Logged in with SPN: $AZURE_SPN_NAME ($AZURE_CLIENT_ID)"
