# param(
#     [string]$resourceGroup,
#     [string]$registryName = ""
# )

# if (-not $registryName) {
#     # Use resource group name as part of registry name
#     $registryName = "$($resourceGroup)registry"
# }

# Write-Host "Building and pushing Docker images to $registryName..."

# # Login to Azure
# Write-Host "Logging into Azure..."
# az account show > $null
# if ($LASTEXITCODE -ne 0) {
#     Write-Host "Please log in to Azure..."
#     az login
# }

# # Set subscription
# $subscription = az account show --query id -o tsv
# Write-Host "Using subscription: $subscription"

# # Log in to ACR
# Write-Host "Logging into Azure Container Registry..."
# az acr login --name $registryName

# # Build and push frontend image
# Write-Host "Building and pushing frontend image..."
# docker build -t "$registryName.azurecr.io/frontend:latest" ./src/frontend
# docker push "$registryName.azurecr.io/frontend:latest"

# # Build and push backend image
# Write-Host "Building and pushing API image..."
# docker build -t "$registryName.azurecr.io/api:latest" -f ./src/api/ApiApp.Dockerfile ./src/api
# docker push "$registryName.azurecr.io/api:latest"

# Write-Host "Docker images built and pushed successfully."
# Write-Host "Now you can run 'azd up' to deploy your application." 