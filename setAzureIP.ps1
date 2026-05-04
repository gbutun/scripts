<#
AnkaCore Systems - Azure Storage Firewall IP Update Script

Purpose:
  Updates an Azure Storage Account network rule with the current public IPv4
  address of the machine running this script. If the public IP changed since
  the last run, the script removes the previous IP rule and adds the new one.

Usage:
  .\setAzureIP.ps1 -ResourceGroup <resource-group> -StorageAccount <storage-account>

Required information and tools:
  - Azure CLI must be installed and available as "az".
  - You must already be logged in with "az login" or authenticated through
    environment variables/service principal credentials.
  - To use the service principal created by setAzureSPN.ps1, run that script
    first in the same PowerShell session.
  - The active Azure identity must have permission to update network rules on
    the target Storage Account.

State file:
  The last known public IP is stored in:
    $HOME\.azure_last_ip

Security notice:
  This script modifies Azure Storage Account firewall/network rules. Verify the
  resource group and storage account before running it in production.

Disclaimer:
  This script is provided by the AnkaCore Systems team as-is, without
  warranties or guarantees of any kind. AnkaCore Systems and its contributors
  are not liable for service interruptions, misconfiguration, security exposure,
  data loss, billing charges, access changes, or any other damages resulting
  from the use, failure, or modification of this script. Review and test this
  script in your own environment before use.
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [Parameter(Mandatory = $true)]
    [string]$StorageAccount
)

$ErrorActionPreference = "Stop"

$StateFile = Join-Path $HOME ".azure_last_ip"

if ($env:AZURE_CLIENT_ID -and $env:AZURE_CLIENT_SECRET -and $env:AZURE_TENANT_ID) {
    if (-not $env:AZURE_SPN_NAME) {
        Write-Host "AZURE_SPN_NAME is not set. Cannot verify the SPN identity."
        Write-Host "Continuing with current Azure account."
    }
    else {
        $ExpectedSpnClientId = az ad sp list `
            --display-name $env:AZURE_SPN_NAME `
            --query "[0].appId" `
            -o tsv 2>$null

        if (-not $ExpectedSpnClientId) {
            Write-Host "SPN not found in Azure AD: $env:AZURE_SPN_NAME"
            Write-Host "Continuing with current Azure account."
        }
        elseif ($ExpectedSpnClientId -ne $env:AZURE_CLIENT_ID) {
            Write-Host "AZURE_CLIENT_ID does not match SPN: $env:AZURE_SPN_NAME"
            Write-Host "Expected: $ExpectedSpnClientId"
            Write-Host "Found:    $env:AZURE_CLIENT_ID"
            Write-Host "Continuing with current Azure account."
        }
        else {
            $CurrentAccountId = az account show --query user.name -o tsv 2>$null

            if ($CurrentAccountId -eq $env:AZURE_CLIENT_ID) {
                Write-Host "Already logged in with SPN: $env:AZURE_CLIENT_ID"
            }
            else {
                Write-Host "Verified SPN environment variables for: $env:AZURE_SPN_NAME"
                Write-Host "Current Azure account: $(if ($CurrentAccountId) { $CurrentAccountId } else { 'not logged in' })"
                $UseSpn = Read-Host "Use SPN account now? [y/N]"

                if ($UseSpn -match "^[Yy]$") {
                    az login --service-principal `
                        --username $env:AZURE_CLIENT_ID `
                        --password $env:AZURE_CLIENT_SECRET `
                        --tenant $env:AZURE_TENANT_ID 1>$null

                    if ($env:AZURE_SUBSCRIPTION_ID) {
                        az account set --subscription $env:AZURE_SUBSCRIPTION_ID
                    }

                    Write-Host "Logged in with SPN: $env:AZURE_CLIENT_ID"
                }
                else {
                    Write-Host "Continuing with current Azure account."
                }
            }
        }
    }
}
else {
    Write-Host "No SPN environment variables found. Continuing with current Azure account."
}

$CurrentIp = (Invoke-RestMethod -Uri "https://api.ipify.org" -Headers @{ "Accept" = "text/plain" }).Trim()

if ($CurrentIp -notmatch "^([0-9]{1,3}\.){3}[0-9]{1,3}$") {
    throw "Invalid IPv4 address detected: $CurrentIp"
}

Write-Host "Current public IP: $CurrentIp"

$LastIp = ""
if (Test-Path $StateFile) {
    $LastIp = (Get-Content $StateFile -Raw).Trim()
}

if ($CurrentIp -eq $LastIp) {
    Write-Host "IP unchanged. Ensuring it is allowed in Azure."
}
else {
    Write-Host "IP changed: $LastIp -> $CurrentIp"
}

if ($LastIp -and $LastIp -ne $CurrentIp) {
    Write-Host "Removing old IP: $LastIp"
    az storage account network-rule remove `
        --resource-group $ResourceGroup `
        --account-name $StorageAccount `
        --ip-address $LastIp
}

Write-Host "Adding new IP: $CurrentIp"
az storage account network-rule add `
    --resource-group $ResourceGroup `
    --account-name $StorageAccount `
    --ip-address $CurrentIp

Set-Content -Path $StateFile -Value $CurrentIp -Encoding ascii

Write-Host "Update complete."
