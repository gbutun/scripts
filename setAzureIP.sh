#!/usr/bin/env bash
set -euo pipefail

RG="my-resource-group"
STORAGE_ACCOUNT="mystorageaccount"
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
