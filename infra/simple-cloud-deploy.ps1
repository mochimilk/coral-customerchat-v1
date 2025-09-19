# #!/usr/bin/env pwsh
# # simple-cloud-deploy.ps1 - Simplified cloud deployment with modified Dockerfile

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

# # Step 2: Build Images in ACR Tasks (cloud-based build)
# Write-Host "Step 2: Building Docker images in Azure Container Registry..." -ForegroundColor Green

# # Set the current directory to the repository root
# $repoRoot = git rev-parse --show-toplevel 2>$null
# if (-not $repoRoot) {
#     # If not in a git repo, use current directory's parent
#     $repoRoot = Join-Path (Get-Location) ".." -Resolve
# }

# # Define image names
# $frontendImageName = "km-app:$imageTag"
# $apiImageName = "km-api:$imageTag"

# # Build frontend image in the cloud
# Write-Host "Building frontend Docker image in ACR..."
# $frontendPath = Join-Path $repoRoot "src/frontend"
# az acr build --registry $acr.name --image $frontendImageName --file "$frontendPath/Dockerfile" $frontendPath

# # Build API image in the cloud with the simplified Dockerfile
# Write-Host "Building API Docker image in ACR using simplified Dockerfile..."
# $apiPath = Join-Path $repoRoot "src/api"
# az acr build --registry $acr.name --image $apiImageName --file "$apiPath/ApiApp.Simple.Dockerfile" $apiPath

# # Full image names with registry
# $frontendImageFullName = "$($acr.loginServer)/$frontendImageName"
# $apiImageFullName = "$($acr.loginServer)/$apiImageName"

# # Step 3: Update App Service Container Configuration
# Write-Host "Step 3: Updating App Service container configuration..." -ForegroundColor Green

# # Get App Service names
# $webApps = az webapp list --resource-group $resourceGroupName --query "[].name" -o tsv

# # Find frontend and api web apps
# $frontendApp = $webApps | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
# $apiApp = $webApps | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1

# if ($frontendApp) {
#     Write-Host "Updating frontend app: $frontendApp"
#     az webapp config container set --name $frontendApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $frontendImageFullName `
#         --docker-registry-server-url "https://$($acr.loginServer)" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
# }

# if ($apiApp) {
#     Write-Host "Updating API app: $apiApp"
#     az webapp config container set --name $apiApp --resource-group $resourceGroupName `
#         --docker-custom-image-name $apiImageFullName `
#         --docker-registry-server-url "https://$($acr.loginServer)" `
#         --docker-registry-server-user $acrUsername `
#         --docker-registry-server-password $acrPassword
# }

# # Step 4: Restart the Web Apps
# Write-Host "Step 4: Restarting web apps..." -ForegroundColor Green

# if ($frontendApp) {
#     Write-Host "Restarting frontend app: $frontendApp"
#     az webapp restart --name $frontendApp --resource-group $resourceGroupName
# }

# if ($apiApp) {
#     Write-Host "Restarting API app: $apiApp"
#     az webapp restart --name $apiApp --resource-group $resourceGroupName
# }

# Write-Host "Simple cloud deployment complete!" -ForegroundColor Green
# Write-Host "Frontend: https://$frontendApp.azurewebsites.net"
# Write-Host "API: https://$apiApp.azurewebsites.net"

# # Note about SQL connectivity
# Write-Host ""
# Write-Host "Note: This deployment uses a simplified API Dockerfile without SQL drivers." -ForegroundColor Yellow 
# Write-Host "If your application needs SQL connectivity, you will need to set up an alternative solution." -ForegroundColor Yellow 