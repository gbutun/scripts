#!/usr/bin/env bash
#
# AnkaCore Systems - Azure Storage Firewall IP Update Script
#
# Purpose:
#   Updates an Azure Storage Account network rule with the current public IP
#   address of the machine running this script. If the public IP changed since
#   the last run, the script removes the previous IP rule and adds the new one.
#
# Usage:
#   ./setAzureIP.sh <resource-group> <storage-account>
#
# Required information and tools:
#   - Azure CLI must be installed and available as "az".
#   - curl must be installed and available as "curl".
#   - You must already be logged in with "az login" or authenticated through
#     environment variables/service principal credentials.
#   - To use the service principal created by setAzureSPN.sh, source that
#     script first so AZURE_CLIENT_ID, AZURE_CLIENT_SECRET, AZURE_TENANT_ID,
#     AZURE_SUBSCRIPTION_ID, and AZURE_SPN_NAME are available in the current
#     shell.
#   - The active Azure identity must have permission to update network rules
#     on the target Storage Account.
#   - The resource group and storage account name must be provided as command
#     line parameters.
#
# State file:
#   The last known public IP is stored in:
#     $HOME/.azure_last_ip
#
# Security notice:
#   This script modifies Azure Storage Account firewall/network rules. Verify
#   the resource group and storage account before running it in production.
#
# Disclaimer:
#   This script is provided by the AnkaCore Systems team as-is, without
#   warranties or guarantees of any kind. AnkaCore Systems and its
#   contributors are not liable for service interruptions, misconfiguration,
#   security exposure, data loss, billing charges, access changes, or any
#   other damages resulting from the use, failure, or modification of this
#   script. Review and test this script in your own environment before use.

set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <resource-group> <storage-account>"
  exit 1
fi

RG="$1"
STORAGE_ACCOUNT="$2"
STATE_FILE="$HOME/.azure_last_ip"

if [[ -n "${AZURE_CLIENT_ID:-}" && -n "${AZURE_CLIENT_SECRET:-}" && -n "${AZURE_TENANT_ID:-}" ]]; then
  if [[ -z "${AZURE_SPN_NAME:-}" ]]; then
    echo "AZURE_SPN_NAME is not set. Cannot verify the SPN identity."
    echo "Continuing with current Azure account."
  else
    EXPECTED_SPN_CLIENT_ID="$(az ad sp list \
      --display-name "$AZURE_SPN_NAME" \
      --query "[0].appId" \
      -o tsv 2>/dev/null || true)"

    if [[ -z "$EXPECTED_SPN_CLIENT_ID" ]]; then
      echo "SPN not found in Azure AD: $AZURE_SPN_NAME"
      echo "Continuing with current Azure account."
    elif [[ "$EXPECTED_SPN_CLIENT_ID" != "$AZURE_CLIENT_ID" ]]; then
      echo "AZURE_CLIENT_ID does not match SPN: $AZURE_SPN_NAME"
      echo "Expected: $EXPECTED_SPN_CLIENT_ID"
      echo "Found:    $AZURE_CLIENT_ID"
      echo "Continuing with current Azure account."
    else
      CURRENT_ACCOUNT_ID="$(az account show --query user.name -o tsv 2>/dev/null || true)"

      if [[ "$CURRENT_ACCOUNT_ID" == "$AZURE_CLIENT_ID" ]]; then
        echo "Already logged in with SPN: $AZURE_CLIENT_ID"
      else
        echo "Verified SPN environment variables for: $AZURE_SPN_NAME"
        echo "Current Azure account: ${CURRENT_ACCOUNT_ID:-not logged in}"
        read -r -p "Use SPN account now? [y/N]: " USE_SPN

        if [[ "$USE_SPN" =~ ^[Yy]$ ]]; then
          az login --service-principal \
            --username "$AZURE_CLIENT_ID" \
            --password "$AZURE_CLIENT_SECRET" \
            --tenant "$AZURE_TENANT_ID" >/dev/null

          if [[ -n "${AZURE_SUBSCRIPTION_ID:-}" ]]; then
            az account set --subscription "$AZURE_SUBSCRIPTION_ID"
          fi

          echo "Logged in with SPN: $AZURE_CLIENT_ID"
        else
          echo "Continuing with current Azure account."
        fi
      fi
    fi
  fi
else
  echo "No SPN environment variables found. Continuing with current Azure account."
fi

# Get current public IP
CURRENT_IP="$(curl -fsS -4 https://api.ipify.org)"

echo "Current public IP: $CURRENT_IP"

# Read last known IP (if exists)
LAST_IP=""
if [[ -f "$STATE_FILE" ]]; then
  LAST_IP="$(cat "$STATE_FILE")"
fi

# Compare
if [[ "$CURRENT_IP" == "$LAST_IP" ]]; then
  echo "IP unchanged. Ensuring it is allowed in Azure."
else
  echo "IP changed: $LAST_IP -> $CURRENT_IP"
fi

# Remove old IP (if exists)
if [[ -n "$LAST_IP" && "$LAST_IP" != "$CURRENT_IP" ]]; then
  echo "Removing old IP: $LAST_IP"
  az storage account network-rule remove \
    --resource-group "$RG" \
    --account-name "$STORAGE_ACCOUNT" \
    --ip-address "$LAST_IP" || true
fi

# Add new IP
echo "Adding new IP: $CURRENT_IP"
az storage account network-rule add \
  --resource-group "$RG" \
  --account-name "$STORAGE_ACCOUNT" \
  --ip-address "$CURRENT_IP"

# Save new IP
echo "$CURRENT_IP" > "$STATE_FILE"

echo "Update complete."
