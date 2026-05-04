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

# Get current public IP
CURRENT_IP="$(curl -s https://api.ipify.org)"

echo "Current public IP: $CURRENT_IP"

# Read last known IP (if exists)
LAST_IP=""
if [[ -f "$STATE_FILE" ]]; then
  LAST_IP="$(cat "$STATE_FILE")"
fi

# Compare
if [[ "$CURRENT_IP" == "$LAST_IP" ]]; then
  echo "IP unchanged. Nothing to do."
  exit 0
fi

echo "IP changed: $LAST_IP -> $CURRENT_IP"

# Remove old IP (if exists)
if [[ -n "$LAST_IP" ]]; then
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
