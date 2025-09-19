# #!/usr/bin/env pwsh
# # post-deploy-fix.ps1 - Script to fix deployment issues after running deploy.ps1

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

# # Step 2: Build and Push Images to Container Registry
# Write-Host "Step 2: Building and pushing Docker images..." -ForegroundColor Green

# # Set the current directory to the repository root
# $repoRoot = git rev-parse --show-toplevel 2>$null
# if (-not $repoRoot) {
#     # If not in a git repo, use relative path
#     $repoRoot = Join-Path (Get-Location) ".." -Resolve
# }

# # Define image names
# $frontendImageName = "$($acr.loginServer)/km-app:$imageTag"
# $apiImageName = "$($acr.loginServer)/km-api:$imageTag"

# # Login to ACR
# Write-Host "Logging in to ACR..."
# az acr login --name $acr.name

# # Build and push frontend image
# Write-Host "Building frontend Docker image..."
# $frontendPath = Join-Path $repoRoot "src/frontend"
# docker build -t $frontendImageName $frontendPath

# Write-Host "Pushing frontend Docker image to ACR..."
# docker push $frontendImageName

# # Build and push API image
# Write-Host "Building API Docker image..."
# $apiPath = Join-Path $repoRoot "src/api"
# docker build -t $apiImageName -f "$apiPath/ApiApp.Dockerfile" $apiPath

# Write-Host "Pushing API Docker image to ACR..."
# docker push $apiImageName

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

# Write-Host "Deployment fixes complete!" -ForegroundColor Green
# Write-Host "Frontend: https://$frontendApp.azurewebsites.net"
# Write-Host "API: https://$apiApp.azurewebsites.net" 