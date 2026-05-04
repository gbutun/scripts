<#
AnkaCore Systems - Azure Service Principal Setup Script

Purpose:
  Ensures an Azure service principal named "spn-automation" exists with the
  Contributor and Storage Blob Data Contributor roles scoped to the currently
  selected Azure subscription.

  If it already exists, the script logs in with it when credentials are
  available. If it does not exist, the script creates it, writes the generated
  credentials to spn-credentials.json, exports them as Azure environment
  variables for the current PowerShell process, and logs in with the service
  principal.

Required information and tools:
  - Azure CLI must be installed and available as "az".
  - You must already be logged in with "az login".
  - The active Azure account must have permission to create service principals.
  - The active Azure account must have permission to assign the Contributor and
    Storage Blob Data Contributor roles on the subscription.

Security notice:
  spn-credentials.json contains sensitive credentials, including the client
  secret. Store it securely, do not commit it to source control, and rotate the
  credential if it is exposed.

Disclaimer:
  This script is provided by the AnkaCore Systems team as-is, without
  warranties or guarantees of any kind. AnkaCore Systems and its contributors
  are not liable for service interruptions, misconfiguration, security exposure,
  data loss, billing charges, access changes, or any other damages resulting
  from the use, failure, or modification of this script. Review and test this
  script in your own environment before use.
#>

$ErrorActionPreference = "Stop"

$AzureSpnName = "spn-automation"
$SpnCredentialsFile = "spn-credentials.json"

$SubscriptionId = az account show --query id -o tsv
if (-not $SubscriptionId) {
    throw "Unable to determine active Azure subscription. Run 'az login' first."
}

$ExistingClientId = az ad sp list `
    --display-name $AzureSpnName `
    --query "[0].appId" `
    -o tsv 2>$null

if ($ExistingClientId) {
    Write-Host "SPN already exists: $AzureSpnName"

    if ($env:AZURE_CLIENT_ID -eq $ExistingClientId -and $env:AZURE_CLIENT_SECRET -and $env:AZURE_TENANT_ID) {
        $env:AZURE_SUBSCRIPTION_ID = if ($env:AZURE_SUBSCRIPTION_ID) { $env:AZURE_SUBSCRIPTION_ID } else { $SubscriptionId }
    }
    elseif (Test-Path $SpnCredentialsFile) {
        $Credentials = Get-Content $SpnCredentialsFile -Raw | ConvertFrom-Json

        if ($Credentials.clientId -ne $ExistingClientId) {
            throw "SPN exists, but $SpnCredentialsFile does not match $AzureSpnName."
        }

        $env:AZURE_CLIENT_ID = $Credentials.clientId
        $env:AZURE_CLIENT_SECRET = $Credentials.clientSecret
        $env:AZURE_TENANT_ID = $Credentials.tenantId
        $env:AZURE_SUBSCRIPTION_ID = $Credentials.subscriptionId
    }
    else {
        throw "SPN exists, but no matching credentials are available to log in. Export AZURE_CLIENT_SECRET or recreate/reset the SPN credentials."
    }
}
else {
    Write-Host "SPN does not exist. Creating: $AzureSpnName"

    az ad sp create-for-rbac `
        --name $AzureSpnName `
        --role Contributor `
        --scopes "/subscriptions/$SubscriptionId" `
        --sdk-auth | Set-Content -Path $SpnCredentialsFile -Encoding utf8

    $Credentials = Get-Content $SpnCredentialsFile -Raw | ConvertFrom-Json

    $env:AZURE_CLIENT_ID = $Credentials.clientId
    $env:AZURE_CLIENT_SECRET = $Credentials.clientSecret
    $env:AZURE_TENANT_ID = $Credentials.tenantId
    $env:AZURE_SUBSCRIPTION_ID = $SubscriptionId
}

$env:AZURE_SPN_NAME = $AzureSpnName

az role assignment create `
    --assignee $env:AZURE_CLIENT_ID `
    --role "Contributor" `
    --scope "/subscriptions/$SubscriptionId" 1>$null

az role assignment create `
    --assignee $env:AZURE_CLIENT_ID `
    --role "Storage Blob Data Contributor" `
    --scope "/subscriptions/$SubscriptionId" 1>$null

az login --service-principal `
    --username $env:AZURE_CLIENT_ID `
    --password $env:AZURE_CLIENT_SECRET `
    --tenant $env:AZURE_TENANT_ID 1>$null

az account set --subscription $env:AZURE_SUBSCRIPTION_ID

Write-Host "Logged in with SPN: $AzureSpnName ($env:AZURE_CLIENT_ID)"
