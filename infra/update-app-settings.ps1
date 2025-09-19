# #!/usr/bin/env pwsh
# # update-app-settings.ps1 - Script to update App Service settings without Docker builds

# param(
#     [Parameter(Mandatory=$true)]
#     [string]$resourceGroupName,
#     [string]$imageTag = "latest"
# )

# # Step 1: Ensure Container Registry Admin is Enabled
# Write-Host "Step 1: Enabling Container Registry Admin Access..." -ForegroundColor Green
# $acr = az acr list --resource-group $resourceGroupName --query "[0].{name:name, loginServer:loginServer}" | ConvertFrom-Json
# if (-not $acr) {
#     Write-Error "No Azure Container Registry found in resource group $resourceGroupName."
#     exit 1
# }

# Write-Host "Using ACR: $($acr.name) ($($acr.loginServer))"
# az acr update --name $acr.name --admin-enabled true

# # Get the ACR credentials
# $acrCredentials = az acr credential show --name $acr.name | ConvertFrom-Json
# $acrUsername = $acr.name
# $acrPassword = $acrCredentials.passwords[0].value

# # Define image names (without building them)
# $frontendImageName = "$($acr.loginServer)/km-app:$imageTag"
# $apiImageName = "$($acr.loginServer)/km-api:$imageTag"

# # Step 2: Update App Service Container Configuration
# Write-Host "Step 2: Updating App Service container configuration..." -ForegroundColor Green

# # Get App Service names
# $webApps = az webapp list --resource-group $resourceGroupName --query "[].name" -o tsv

# # Find frontend and api web apps
# $frontendApp = $webApps | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
# $apiApp = $webApps | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1

# if ($frontendApp) {
#     Write-Host "Updating frontend app: $frontendApp"
#     az webapp config container set --name $frontendApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $frontendImageName `
#         --docker-registry-server-url "https://$($acr.loginServer)" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
# }

# if ($apiApp) {
#     Write-Host "Updating API app: $apiApp"
#     az webapp config container set --name $apiApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $apiImageName `
#         --docker-registry-server-url "https://$($acr.loginServer)" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
# }

# # Step 3: Restart the Web Apps
# Write-Host "Step 3: Restarting web apps..." -ForegroundColor Green

# if ($frontendApp) {
#     Write-Host "Restarting frontend app: $frontendApp"
#     az webapp restart --name $frontendApp --resource-group $resourceGroupName
# }

# if ($apiApp) {
#     Write-Host "Restarting API app: $apiApp"
#     az webapp restart --name $apiApp --resource-group $resourceGroupName
# }

# Write-Host "App Service settings updated!" -ForegroundColor Green
# Write-Host "NOTE: This script did NOT build or push Docker images. Images named $frontendImageName and $apiImageName must exist in the registry."
# Write-Host "Frontend: https://$frontendApp.azurewebsites.net"
# Write-Host "API: https://$apiApp.azurewebsites.net" 