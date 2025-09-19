#!/usr/bin/env pwsh
# update-app-configuration.ps1 - Update app settings/configuration for frontend and backend

param(
    [Parameter(Mandatory=$true)]
    [string]$resourceGroupName
)

# Get App Service names
Write-Host "Getting App Service names..." -ForegroundColor Green
$webApps = az webapp list --resource-group $resourceGroupName --query "[].name" -o tsv

# Find frontend and api web apps
$frontendApp = $webApps | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
$apiApp = $webApps | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1

if (-not $frontendApp -or -not $apiApp) {
    Write-Error "Could not identify frontend and/or API apps in resource group $resourceGroupName"
    exit 1
}

Write-Host "Found frontend app: $frontendApp"
Write-Host "Found API app: $apiApp"

# Get the API app URLs (both with and without https://)
$apiUrlWithProtocol = "https://$apiApp.azurewebsites.net/api"
$apiUrlNoProtocol = "$apiApp.azurewebsites.net/api"
Write-Host "API URL (with protocol): $apiUrlWithProtocol"
Write-Host "API URL (no protocol): $apiUrlNoProtocol"

# Update frontend app settings
Write-Host "Updating frontend app settings..." -ForegroundColor Green
az webapp config appsettings set --name $frontendApp --resource-group $resourceGroupName --settings VITE_API_BASE_URL="$apiUrlWithProtocol" APP_API_BASE_URL="$apiUrlNoProtocol" WEBSITES_CONTAINER_START_TIME_LIMIT="600"

# Verify the settings were applied
Write-Host "Verifying frontend app settings..." -ForegroundColor Green
$settings = az webapp config appsettings list --name $frontendApp --resource-group $resourceGroupName | ConvertFrom-Json
$appApiBaseUrl = ($settings | Where-Object { $_.name -eq "APP_API_BASE_URL" }).value
Write-Host "Verified APP_API_BASE_URL is set to: $appApiBaseUrl"

# Configure frontend app general settings
Write-Host "Configuring frontend app general settings..." -ForegroundColor Green
az webapp config set --name $frontendApp --resource-group $resourceGroupName --always-on true

# Allow CORS on the API app for the frontend app
Write-Host "Configuring CORS on API app..." -ForegroundColor Green
$frontendUrl = "https://$frontendApp.azurewebsites.net"
az webapp cors add --resource-group $resourceGroupName --name $apiApp --allowed-origins $frontendUrl

# Configure API app settings
Write-Host "Configuring API app settings..." -ForegroundColor Green
az webapp config appsettings set --name $apiApp --resource-group $resourceGroupName --settings CORS_ORIGINS="$frontendUrl" ALLOWED_ORIGINS="$frontendUrl" WEBSITES_HEALTH_CHECK_PATH="/health"

Write-Host "App configuration complete!" -ForegroundColor Green
Write-Host "Frontend: https://$frontendApp.azurewebsites.net"
Write-Host "API: $apiUrlWithProtocol" 