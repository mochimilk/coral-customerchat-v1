#!/usr/bin/env pwsh
# update-acr-firewall.ps1 - Update ACR firewall rules to allow access

param(
    [Parameter(Mandatory=$true)]
    [string]$resourceGroupName
)

# Get ACR details
Write-Host "Getting ACR information from resource group $resourceGroupName..." -ForegroundColor Green
$acr = az acr list --resource-group $resourceGroupName --query "[0].{name:name, loginServer:loginServer}" | ConvertFrom-Json
if (-not $acr) {
    Write-Error "No Azure Container Registry found in resource group $resourceGroupName."
    exit 1
}

Write-Host "Using ACR: $($acr.name) ($($acr.loginServer))"

# Get your current public IP address
Write-Host "Getting your current public IP address..." -ForegroundColor Green
$currentIp = (Invoke-WebRequest -Uri "https://api.ipify.org" -UseBasicParsing).Content
Write-Host "Your current public IP: $currentIp"

# Update ACR network rule to allow access from your IP
Write-Host "Updating ACR network rules..." -ForegroundColor Green
az acr network-rule add --name $acr.name --ip-address $currentIp

# Option 1: Allow all public access (less secure but simplest)
Write-Host "Enabling public network access for ACR..." -ForegroundColor Green
az acr update --name $acr.name --public-network-enabled true

# # Option 2: Allow Azure services to bypass firewall (if Option 1 doesn't work)
# Write-Host "Allowing Azure services to bypass firewall..." -ForegroundColor Green
# az acr update --name $acr.name --data-endpoint-enabled true

Write-Host "ACR firewall rules updated successfully!" -ForegroundColor Green
Write-Host "You should now be able to run the cloud-build-deploy.ps1 script." 