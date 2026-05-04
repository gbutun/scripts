#!/bin/bash
#
# AnkaCore Systems - Azure Service Principal Setup Script
#
# Purpose:
#   Creates an Azure service principal named "spn-automation" with the
#   Contributor role scoped to the currently selected Azure subscription.
#   The generated service principal credentials are written to
#   spn-credentials.json and exported as Azure environment variables.
#
# Required information and tools:
#   - Azure CLI must be installed and available as "az".
#   - jq must be installed and available as "jq".
#   - You must already be logged in with "az login".
#   - The active Azure account must have permission to create service
#     principals and assign the Contributor role on the subscription.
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

# set SPN variables
az ad sp create-for-rbac \
  --name "spn-automation" \
  --role Contributor \
  --scopes /subscriptions/$SUBSCRIPTION_ID \
  --sdk-auth > spn-credentials.json

# export SPN credentials to environment variables
export AZURE_CLIENT_ID=$(jq -r '.clientId' spn-credentials.json)
export AZURE_CLIENT_SECRET=$(jq -r '.clientSecret' spn-credentials.json)
export AZURE_TENANT_ID=$(jq -r '.tenantId' spn-credentials.json)
export AZURE_SUBSCRIPTION_ID=$SUBSCRIPTION_ID
