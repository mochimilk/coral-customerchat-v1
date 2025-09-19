# #!/usr/bin/env pwsh

# # Get resource group name
# $resourceGroups = az group list --query "[].name" -o tsv
# Write-Host "Available resource groups:"
# foreach ($rg in $resourceGroups) {
#     Write-Host "  - $rg"
# }

# # Ask for resource group
# $resourceGroup = Read-Host -Prompt "Enter your resource group name"

# # Find all app services in the resource group
# Write-Host "Finding web apps in $resourceGroup..."
# $webapps = az webapp list --resource-group $resourceGroup --query "[].name" -o tsv

# # Show discovered resources
# Write-Host "Found web apps: $webapps"

# # Check logs for each webapp
# foreach ($webapp in $webapps) {
#     Write-Host "===========================================" 
#     Write-Host "Checking logs for: $webapp"
#     Write-Host "===========================================" 
    
#     # Show the current container settings
#     Write-Host "Container settings:"
#     az webapp config container show --name $webapp --resource-group $resourceGroup
    
#     # Check if the app is running
#     $status = az webapp show --name $webapp --resource-group $resourceGroup --query "state" -o tsv
#     Write-Host "App status: $status"
    
#     # Get the most recent logs
#     Write-Host "Recent logs:"
#     az webapp log tail --name $webapp --resource-group $resourceGroup --provider docker --timeout 60
# } 