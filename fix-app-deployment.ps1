# #!/usr/bin/env pwsh
# # fix-app-deployment.ps1 - Script to fix common AZD deployment issues
# # Run this script after 'azd up' completes to fix application errors

# param(
#     [Parameter(Mandatory=$false)]
#     [string]$resourceGroupName = "",
#     [string]$imageTag = "latest"
# )

# Write-Host "Fixing Azure Container Apps deployment issues..." -ForegroundColor Cyan
# Write-Host "============================================" -ForegroundColor Cyan

# # If resource group not provided, try to get it from AZD environment
# if ([string]::IsNullOrEmpty($resourceGroupName)) {
#     # Check if azd environment exists
#     $azdEnv = azd env get-values 2>$null
#     if ($LASTEXITCODE -eq 0) {
#         $resourceGroupName = $azdEnv | Where-Object { $_ -match "AZURE_RESOURCE_GROUP=(.*)" } | ForEach-Object { $matches[1] }
#     }
    
#     # If still empty, prompt user
#     if ([string]::IsNullOrEmpty($resourceGroupName)) {
#         $resourceGroups = az group list --query "[].name" -o tsv
#         Write-Host "Available resource groups:" -ForegroundColor Yellow
#         $resourceGroups -split "`n" | ForEach-Object { Write-Host "- $_" }
#         $resourceGroupName = Read-Host "Enter resource group name"
#     }
# }

# # Verify resource group exists
# $exists = az group exists --name $resourceGroupName
# if ($exists -ne "true") {
#     Write-Error "Resource group '$resourceGroupName' does not exist."
#     exit 1
# }

# Write-Host "Using resource group: $resourceGroupName" -ForegroundColor Green

# # Get ACR name
# $acrName = az acr list --resource-group $resourceGroupName --query "[0].name" -o tsv
# if ([string]::IsNullOrEmpty($acrName)) {
#     Write-Error "No Azure Container Registry found in resource group $resourceGroupName"
#     exit 1
# }

# Write-Host "Using ACR: $acrName" -ForegroundColor Green

# # Step 1: Enable Container Registry Admin
# Write-Host "STEP 1: Enabling Container Registry Admin..." -ForegroundColor Green
# Write-Host "Running: az acr update --name $acrName --admin-enabled true" -ForegroundColor Gray
# az acr update --name $acrName --admin-enabled true
# Write-Host "ACR admin enabled." -ForegroundColor Green

# # Get ACR credentials
# $acrCredentials = az acr credential show --name $acrName | ConvertFrom-Json
# $acrUsername = $acrCredentials.username
# $acrPassword = $acrCredentials.passwords[0].value

# # Step 2: Build and Push Images to Container Registry
# Write-Host "STEP 2: Building and pushing Docker images..." -ForegroundColor Green

# # Frontend image
# Write-Host "Building frontend image..." -ForegroundColor Yellow
# $frontendImageName = "$acrName.azurecr.io/frontend:$imageTag"
# $frontendPath = Join-Path (Get-Location) "src\frontend"
# Push-Location $frontendPath
# Write-Host "Running: az acr build --registry $acrName --image frontend:$imageTag --file Dockerfile ." -ForegroundColor Gray
# az acr build --registry $acrName --image "frontend:$imageTag" --file Dockerfile .
# Pop-Location

# # Backend image
# Write-Host "Building backend image..." -ForegroundColor Yellow
# $backendImageName = "$acrName.azurecr.io/backend:$imageTag"
# $backendPath = Join-Path (Get-Location) "src\api"
# Push-Location $backendPath
# Write-Host "Running: az acr build --registry $acrName --image backend:$imageTag --file ApiApp.Dockerfile ." -ForegroundColor Gray
# az acr build --registry $acrName --image "backend:$imageTag" --file ApiApp.Dockerfile .
# Pop-Location

# # Step 3: Update App Service Container Configuration
# Write-Host "STEP 3: Updating App Service Container Configuration..." -ForegroundColor Green

# # Get web app names
# $webApps = az webapp list --resource-group $resourceGroupName --query "[].name" -o tsv
# if ([string]::IsNullOrEmpty($webApps)) {
#     Write-Host "No web apps found in resource group $resourceGroupName. Looking for Container Apps..." -ForegroundColor Yellow
    
#     # Check for Container Apps instead
#     $containerApps = az containerapp list --resource-group $resourceGroupName --query "[].name" -o tsv
#     if (![string]::IsNullOrEmpty($containerApps)) {
#         Write-Host "Found Container Apps instead of Web Apps. Container Apps don't need the same fixes." -ForegroundColor Yellow
#         Write-Host "This script is designed for App Service deployments. Exiting."
#         exit 0
#     }
    
#     Write-Error "No web apps or container apps found in resource group $resourceGroupName"
#     exit 1
# }

# $frontendApp = ($webApps -split "`n") | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
# $apiApp = ($webApps -split "`n") | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1

# if ($frontendApp) {
#     Write-Host "Updating frontend app ($frontendApp) configuration..." -ForegroundColor Yellow
#     Write-Host "Running: az webapp config container set --name $frontendApp --resource-group $resourceGroupName ..." -ForegroundColor Gray
    
#     az webapp config container set --name $frontendApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $frontendImageName `
#         --docker-registry-server-url "https://$acrName.azurecr.io" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
    
#     Write-Host "Frontend app configuration updated." -ForegroundColor Green
# }

# if ($apiApp) {
#     Write-Host "Updating backend app ($apiApp) configuration..." -ForegroundColor Yellow
#     Write-Host "Running: az webapp config container set --name $apiApp --resource-group $resourceGroupName ..." -ForegroundColor Gray
    
#     az webapp config container set --name $apiApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $backendImageName `
#         --docker-registry-server-url "https://$acrName.azurecr.io" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
    
#     Write-Host "Backend app configuration updated." -ForegroundColor Green
# }

# # Step 4: Restart the Web Apps
# Write-Host "STEP 4: Restarting Web Apps..." -ForegroundColor Green

# if ($frontendApp) {
#     Write-Host "Restarting frontend app ($frontendApp)..." -ForegroundColor Yellow
#     Write-Host "Running: az webapp restart --name $frontendApp --resource-group $resourceGroupName" -ForegroundColor Gray
#     az webapp restart --name $frontendApp --resource-group $resourceGroupName
#     Write-Host "Frontend app restarted." -ForegroundColor Green
# }

# if ($apiApp) {
#     Write-Host "Restarting backend app ($apiApp)..." -ForegroundColor Yellow
#     Write-Host "Running: az webapp restart --name $apiApp --resource-group $resourceGroupName" -ForegroundColor Gray
#     az webapp restart --name $apiApp --resource-group $resourceGroupName
#     Write-Host "Backend app restarted." -ForegroundColor Green
# }

# # Display summary information
# Write-Host "`nDeployment fixes completed!" -ForegroundColor Cyan
# Write-Host "============================================" -ForegroundColor Cyan
# Write-Host "Resource Group: $resourceGroupName" -ForegroundColor Green

# if ($frontendApp) {
#     $frontendUrl = az webapp show --name $frontendApp --resource-group $resourceGroupName --query "defaultHostName" -o tsv
#     Write-Host "Frontend URL: https://$frontendUrl" -ForegroundColor Green
# }

# if ($apiApp) {
#     $apiUrl = az webapp show --name $apiApp --resource-group $resourceGroupName --query "defaultHostName" -o tsv
#     Write-Host "API URL: https://$apiUrl/api" -ForegroundColor Green
# }

# Write-Host ""
# Write-Host "To run these fixes again in the future, simply execute:" -ForegroundColor Yellow
# Write-Host "   .\fix-app-deployment.ps1 -resourceGroupName $resourceGroupName" -ForegroundColor Yellow 