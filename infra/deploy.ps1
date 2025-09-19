# #!/usr/bin/env pwsh
# # deploy.ps1 - Direct deployment script for Coral UI Components using Azure CLI

# # Parameters
# param(
#     [string]$environmentName = "coral-dev",
#     [string]$location = "eastus",
#     [string]$contentUnderstandingLocation = "swedencentral",
#     [string]$secondaryLocation = "eastus2",
#     [switch]$useExisting,
#     [string]$resourceGroupName = ""
# )

# # Function to create a random suffix
# function Get-RandomSuffix {
#     $random = -join ((48..57) + (97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
#     return $random
# }

# # Create unique names if not provided
# if ([string]::IsNullOrEmpty($resourceGroupName)) {
#     $suffix = Get-RandomSuffix
#     $resourceGroupName = "rg-$environmentName-$suffix"
# }
# Write-Host "Resource Group Name: $resourceGroupName"

# # Login to Azure (if not already logged in)
# Write-Host "Checking Azure login status..."
# $loginStatus = az account show --query name -o tsv 2>$null
# if (-not $loginStatus) {
#     Write-Host "Not logged in to Azure. Initiating login..."
#     az login
# } else {
#     Write-Host "Already logged in as: $loginStatus"
# }

# # Select subscription
# $subscriptions = az account list --query "[].{Name:name, Id:id}" -o json | ConvertFrom-Json
# if ($subscriptions.Count -gt 1) {
#     Write-Host "Available subscriptions:"
#     for ($i = 0; $i -lt $subscriptions.Count; $i++) {
#         Write-Host "$($i+1). $($subscriptions[$i].Name) ($($subscriptions[$i].Id))"
#     }
    
#     $selection = Read-Host "Select subscription number (default: 1)"
#     if (-not $selection) { $selection = 1 }
#     $subscriptionId = $subscriptions[$selection-1].Id
#     az account set --subscription $subscriptionId
#     Write-Host "Selected subscription: $($subscriptions[$selection-1].Name)"
# } else {
#     $subscriptionId = $subscriptions.Id
#     Write-Host "Using subscription: $($subscriptions.Name)"
# }

# # Create or use existing resource group
# if (-not $useExisting) {
#     Write-Host "Creating resource group $resourceGroupName in $location..."
#     az group create --name $resourceGroupName --location $location
# } else {
#     $resourceGroups = az group list --query "[].name" -o tsv
#     Write-Host "Available resource groups:"
#     $resourceGroups -split "`n" | ForEach-Object { Write-Host "- $_" }
    
#     if ([string]::IsNullOrEmpty($resourceGroupName)) {
#         $resourceGroupName = Read-Host "Enter resource group name to use"
#     }
    
#     # Verify resource group exists
#     $exists = az group exists --name $resourceGroupName
#     if ($exists -eq "false") {
#         Write-Error "Resource group $resourceGroupName does not exist."
#         exit 1
#     }
# }

# # Generate a unique suffix for resource names
# $resourceSuffix = $resourceGroupName.Split('-')[-1]
# if ([string]::IsNullOrEmpty($resourceSuffix) -or $resourceSuffix.Length -lt 6) {
#     $resourceSuffix = Get-RandomSuffix
# }

# # Deploy Bicep template with resource name collision handling
# Write-Host "Deploying Bicep template to $resourceGroupName..."
# try {
#     az deployment group create `
#         --resource-group $resourceGroupName `
#         --template-file ./main.bicep `
#         --parameters environmentName=$environmentName `
#         --parameters contentUnderstandingLocation=$contentUnderstandingLocation `
#         --parameters secondaryLocation=$secondaryLocation `
#         --parameters deploymentType="GlobalStandard" `
#         --parameters gptModelName="gpt-4o-mini" `
#         --parameters gptDeploymentCapacity=30 `
#         --parameters embeddingModel="text-embedding-ada-002" `
#         --parameters embeddingDeploymentCapacity=80 `
#         --parameters resourceSuffix=$resourceSuffix `
#         --parameters imageTag="latest_migrated"
# } catch {
#     Write-Warning "Initial deployment failed. This might be due to name conflicts. Retrying with a unique suffix..."
#     $uniqueSuffix = Get-RandomSuffix
#     az deployment group create `
#         --resource-group $resourceGroupName `
#         --template-file ./main.bicep `
#         --parameters environmentName=$environmentName `
#         --parameters contentUnderstandingLocation=$contentUnderstandingLocation `
#         --parameters secondaryLocation=$secondaryLocation `
#         --parameters deploymentType="GlobalStandard" `
#         --parameters gptModelName="gpt-4o-mini" `
#         --parameters gptDeploymentCapacity=30 `
#         --parameters embeddingModel="text-embedding-ada-002" `
#         --parameters embeddingDeploymentCapacity=80 `
#         --parameters resourceSuffix=$uniqueSuffix `
#         --parameters imageTag="latest_migrated"
# }

# # Get deployment outputs
# Write-Host "Getting deployment outputs..."
# $outputs = az deployment group show --resource-group $resourceGroupName --name main --query properties.outputs

# # Display outputs
# Write-Host "Deployment outputs:"
# Write-Host $outputs

# # Save outputs to a file
# $outputs | Out-File -FilePath "./deployment-outputs.json"
# Write-Host "Outputs saved to ./deployment-outputs.json"

# # Run post-deployment script if it exists
# if (Test-Path "./scripts/post-deploy.ps1") {
#     Write-Host "Running post-deployment script..."
#     $env:AZURE_RESOURCE_GROUP = $resourceGroupName
#     $env:AZURE_SUBSCRIPTION_ID = $subscriptionId
#     ./scripts/post-deploy.ps1
# }

# Write-Host "Deployment complete!"
# Write-Host "To access your deployed resources, check the Azure portal: https://portal.azure.com/#@/resource/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/overview"

# # Return the resource group name to the caller
# return $resourceGroupName 