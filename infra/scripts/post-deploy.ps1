#!/usr/bin/env pwsh
# post-deploy.ps1 - Post-deployment script for Coral UI Components

Write-Host "Starting post-deployment tasks..."

# Get the current resource group and deployment output
$resourceGroup = $env:AZURE_RESOURCE_GROUP
$subscription = $env:AZURE_SUBSCRIPTION_ID

Write-Host "Resource Group: $resourceGroup"
Write-Host "Subscription: $subscription"

# Get Azure resources and endpoints
$resources = az resource list --resource-group $resourceGroup | ConvertFrom-Json
Write-Host "Deployed resources:"
$resources | ForEach-Object { Write-Host "- $($_.name) ($($_.type))" }

# Get output values from the bicep deployment
Write-Host "Retrieving deployment outputs..."
$outputs = az deployment group show --resource-group $resourceGroup --name main --query properties.outputs | ConvertFrom-Json
Write-Host "Deployment outputs retrieved."

if ($outputs) {
    Write-Host "Setting deployment outputs as environment variables..."
    
    # Convert Bicep outputs to environment variables for azd
    $outputProps = $outputs.PSObject.Properties
    foreach ($prop in $outputProps) {
        $name = $prop.Name
        $value = $prop.Value.value
        
        # Skip non-string values that can't be environment variables
        if ($value -is [System.String]) {
            Write-Host "Setting AZD_$($name)=$($value)"
            # Set as environment variable for the current process
            [Environment]::SetEnvironmentVariable("AZD_$name", $value)
            
            # Also set for azd
            az config set defaults.azd_env_$name=$value --only-show-errors
        }
    }
    
    # Set specific keys for frontend and API services
    if ($outputs.API_APP_URL -and $outputs.API_APP_URL.value) {
        Write-Host "Setting API_URI for frontend service"
        az config set defaults.API_URI=$outputs.API_APP_URL.value --only-show-errors
    }
    
    if ($outputs.APPINSIGHTS_INSTRUMENTATIONKEY -and $outputs.APPINSIGHTS_INSTRUMENTATIONKEY.value) {
        Write-Host "Setting APPLICATIONINSIGHTS_CONNECTION_STRING"
        $appInsightsKey = $outputs.APPINSIGHTS_INSTRUMENTATIONKEY.value
        $appInsightsConnString = "InstrumentationKey=$appInsightsKey"
        az config set defaults.APPLICATIONINSIGHTS_CONNECTION_STRING=$appInsightsConnString --only-show-errors
    }
}

# Update container app settings if needed
if ($outputs.API_APP_URL -and $outputs.API_APP_URL.value) {
    Write-Host "Retrieving frontend container app name..."
    $frontendApp = $resources | Where-Object { $_.type -eq "Microsoft.App/containerApps" -and $_.name -like "*frontend*" } | Select-Object -First 1
    
    if ($frontendApp) {
        Write-Host "Setting environment variables for frontend container app: $($frontendApp.name)"
        az containerapp env-var set --name $frontendApp.name --resource-group $resourceGroup --set-env-vars "VITE_API_BASE_URL=$($outputs.API_APP_URL.value)" --output none
    }
}

Write-Host "Post-deployment tasks completed successfully." 