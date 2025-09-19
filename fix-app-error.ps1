# #!/usr/bin/env pwsh

# # Get resource group name
# $resourceGroups = az group list --query "[].name" -o tsv
# Write-Host "Available resource groups:"
# foreach ($rg in $resourceGroups) {
#     Write-Host "  - $rg"
# }

# # Ask for resource group
# $resourceGroup = Read-Host -Prompt "Enter your resource group name"

# # Find all container registries and app services in the resource group
# Write-Host "Finding resources in $resourceGroup..."
# $registries = az acr list --resource-group $resourceGroup --query "[].name" -o tsv
# $webapps = az webapp list --resource-group $resourceGroup --query "[].name" -o tsv

# # Show discovered resources
# Write-Host "Found container registries: $registries"
# Write-Host "Found web apps: $webapps"

# if (!$registries) {
#     Write-Host "No container registry found. Cannot continue."
#     exit 1
# }

# # We'll use the first registry found
# $registryName = $registries[0]
# Write-Host "Using container registry: $registryName"

# # Get registry login server
# $loginServer = az acr show --name $registryName --resource-group $resourceGroup --query "loginServer" -o tsv
# if (!$loginServer) {
#     Write-Host "Failed to get login server. Cannot continue."
#     exit 1
# }

# Write-Host "Registry login server: $loginServer"

# # Log in to the container registry
# Write-Host "Logging in to container registry..."
# az acr login --name $registryName

# # Build and push frontend image
# Write-Host "Building and pushing frontend Docker image..."
# docker build -t "$loginServer/frontend:latest" ./src/frontend
# docker push "$loginServer/frontend:latest"

# # Build and push backend image
# Write-Host "Building and pushing backend Docker image..."
# docker build -t "$loginServer/api:latest" -f ./src/api/ApiApp.Dockerfile ./src/api
# docker push "$loginServer/api:latest"

# # Get registry credentials for app service
# $username = az acr credential show --name $registryName --query "username" -o tsv
# $password = az acr credential show --name $registryName --query "passwords[0].value" -o tsv

# # Update all web apps to use the container images
# foreach ($webapp in $webapps) {
#     Write-Host "Updating web app: $webapp"
    
#     # Check if this is the frontend or backend app based on name
#     $imageName = ""
#     if ($webapp -like "*-app") {
#         $imageName = "$loginServer/frontend:latest"
#     } elseif ($webapp -like "*-api") {
#         $imageName = "$loginServer/api:latest"
#     } else {
#         Write-Host "  Cannot determine if $webapp is frontend or backend. Skipping."
#         continue
#     }
    
#     Write-Host "  Using image: $imageName"
    
#     # Update container configuration
#     az webapp config container set --name $webapp --resource-group $resourceGroup `
#         --docker-custom-image-name $imageName `
#         --docker-registry-server-url "https://$loginServer" `
#         --docker-registry-server-user $username `
#         --docker-registry-server-password $password
    
#     # Restart the app
#     Write-Host "  Restarting $webapp..."
#     az webapp restart --name $webapp --resource-group $resourceGroup
# }

# Write-Host "All done! Wait a few minutes and check if your apps are now working."
# Write-Host "Frontend should be at: https://YOURAPP-app.azurewebsites.net"
# Write-Host "Backend should be at: https://YOURAPP-api.azurewebsites.net" 