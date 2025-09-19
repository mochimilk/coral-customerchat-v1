#!/usr/bin/env pwsh
# deploy-all.ps1 - Complete end-to-end deployment script

param(
    [string]$environmentName = "coral-dev",
    [string]$location = "eastus",
    [string]$contentUnderstandingLocation = "swedencentral",
    [string]$secondaryLocation = "eastus2",
    [string]$deploymentType = "GlobalStandard",
    [string]$gptModelName = "gpt-4o-mini",
    [int]$gptDeploymentCapacity = 30,
    [string]$embeddingModel = "text-embedding-ada-002",
    [int]$embeddingDeploymentCapacity = 70,
    [string]$imageTag = "latest",
    [string]$resourceSuffix = "",
    [switch]$useExistingResourceGroup,
    [switch]$useAzd,
    [switch]$forcePurgeKeyVault
)

# Function to check if a name is already in use for a specific resource type
function Test-ResourceNameAvailability {
    param (
        [string]$resourceType, # keyvault, acr
        [string]$name
    )
    
    $isAvailable = $true
    $conflictType = "none" # none, active, soft-deleted
    
    try {
        if ($resourceType -eq "keyvault") {
            # Check if Key Vault exists
            $vault = az keyvault show --name $name 2>$null
            if ($LASTEXITCODE -eq 0) {
                $isAvailable = $false
                $conflictType = "active"
            } else {
                # Check if it's in soft-deleted state
                $softDeletedVault = az keyvault list-deleted --query "[?name=='$name']" | ConvertFrom-Json
                if ($softDeletedVault -and $softDeletedVault.Count -gt 0) {
                    $isAvailable = $false
                    $conflictType = "soft-deleted"
                }
            }
        }
        elseif ($resourceType -eq "acr") {
            # Check if ACR name is available
            # ACR doesn't provide a direct way to check in PowerShell/CLI, so we'll check if it exists globally
            $acrNameCheckResult = az acr check-name --name $name 2>$null | ConvertFrom-Json
            if ($acrNameCheckResult -and -not $acrNameCheckResult.nameAvailable) {
                $isAvailable = $false
                $conflictType = "active" # ACR doesn't have soft-delete concept
            }
        }
    }
    catch {
        Write-Warning "Error checking resource name availability: $_"
        # Assume not available on error to be safe
        $isAvailable = $false
        $conflictType = "unknown"
    }
    
    return $isAvailable, $conflictType
}

# Function to generate and validate resource names
function Get-ValidResourceNames {
    param (
        [string]$basePrefix,
        [string]$initialSuffix,
        [switch]$forcePurge
    )
    
    $attemptCount = 0
    $maxAttempts = 5
    $currentSuffix = $initialSuffix
    
    while ($attemptCount -lt $maxAttempts) {
        $attemptCount++
        
        if ([string]::IsNullOrEmpty($currentSuffix)) {
            $randomSuffix = -join ((48..57) + (97..122) | Get-Random -Count 8 | ForEach-Object { [char]$_ })
            $currentSuffix = $randomSuffix
        }
        
        # Build resource names
        $kvName = "${basePrefix}${currentSuffix}-kv"
        $acrName = "${basePrefix}${currentSuffix}registry"
        
        Write-Host "Checking availability of resource names (attempt $attemptCount):" -ForegroundColor Yellow
        Write-Host "  Key Vault: $kvName" -ForegroundColor Yellow
        Write-Host "  Container Registry: $acrName" -ForegroundColor Yellow
        
        # Check Key Vault availability
        $kvAvailable, $kvConflictType = Test-ResourceNameAvailability -resourceType "keyvault" -name $kvName
        
        # Check ACR availability
        $acrAvailable, $acrConflictType = Test-ResourceNameAvailability -resourceType "acr" -name $acrName
        
        # Handle Key Vault soft-delete if specified
        if (-not $kvAvailable -and $kvConflictType -eq "soft-deleted" -and $forcePurge) {
            Write-Host "Purging soft-deleted Key Vault: $kvName" -ForegroundColor Yellow
            az keyvault purge --name $kvName
            # Wait a moment for purge to take effect
            Start-Sleep -Seconds 10
            $kvAvailable = $true
        }
        
        # If both are available, return the names
        if ($kvAvailable -and $acrAvailable) {
            Write-Host "Resource names are available." -ForegroundColor Green
            return $true, $currentSuffix, $kvName, $acrName
        }
        
        # Generate a new suffix for the next attempt
        $currentSuffix = -join ((48..57) + (97..122) | Get-Random -Count 12 | ForEach-Object { [char]$_ })
        Write-Host "Generated new suffix for next attempt: $currentSuffix" -ForegroundColor Yellow
    }
    
    Write-Error "Failed to find available resource names after $maxAttempts attempts."
    return $false, $currentSuffix, $null, $null
}

# Function to prompt for location with default value
function Get-AzureLocation {
    param (
        [string]$defaultLocation = "eastus"
    )
    
    # Get available locations
    Write-Host "Available Azure locations:" -ForegroundColor Yellow
    $locations = az account list-locations --query "[].{name:name, displayName:displayName}" --output json | ConvertFrom-Json
    
    # Display a compact list of locations with display names
    $locationTable = @{}
    for ($i = 0; $i -lt [Math]::Min($locations.Count, 20); $i++) {
        $locationTable[$locations[$i].name] = $locations[$i].displayName
        Write-Host "  $($locations[$i].name) ($($locations[$i].displayName))" -ForegroundColor White
    }
    
    Write-Host "  ..." -ForegroundColor White
    Write-Host "Default: $defaultLocation (East US)" -ForegroundColor Green
    
    # Prompt for location
    $inputLocation = Read-Host "Enter Azure region for deployment or press Enter for default [$defaultLocation]"
    
    # Use default if empty
    if ([string]::IsNullOrWhiteSpace($inputLocation)) {
        return $defaultLocation
    }
    
    # Validate location
    $validLocation = $locations | Where-Object { $_.name -eq $inputLocation }
    if ($validLocation) {
        return $inputLocation
    } else {
        Write-Host "Invalid location. Using default: $defaultLocation" -ForegroundColor Yellow
        return $defaultLocation
    }
}

# Function to wait for API to be available
function Wait-ForApiAvailability {
    param (
        [string]$apiUrl,
        [int]$maxAttempts = 30,
        [int]$delaySeconds = 10
    )
    
    Write-Host "Waiting for API to be available at: $apiUrl" -ForegroundColor Yellow
    $attempts = 0
    
    while ($attempts -lt $maxAttempts) {
        try {
            $response = Invoke-WebRequest -Uri "$apiUrl/health" -Method GET -TimeoutSec 5 -ErrorAction Stop
            if ($response.StatusCode -eq 200) {
                Write-Host "API is now available!" -ForegroundColor Green
                return $true
            }
        }
        catch {
            Write-Host ("Attempt {0} of {1}: API not ready yet..." -f ($attempts + 1), $maxAttempts) -ForegroundColor Yellow
        }
        
        $attempts++
        if ($attempts -lt $maxAttempts) {
            Start-Sleep -Seconds $delaySeconds
        }
    }
    
    Write-Host "API health check failed after $maxAttempts attempts" -ForegroundColor Yellow
    return $false
}

# Function to get API URL
function Get-ApiUrl {
    param (
        [string]$resourceGroupName,
        [string]$apiApp,
        [string]$containerApps
    )
    
    $apiUrl = ""
    
    # Try Web Apps first - we can predict the URL based on the app name pattern
    if ($apiApp) {
        Write-Host "Using Web App API URL..." -ForegroundColor Green
        $apiUrlNoProtocol = "$apiApp.azurewebsites.net/api"
        $apiUrl = "https://$apiUrlNoProtocol"
    }
    # If no apiApp provided, try to predict it based on naming convention
    elseif ([string]::IsNullOrEmpty($apiUrl)) {
        Write-Host "Predicting API URL based on naming convention..." -ForegroundColor Yellow
        # The API app name should follow the pattern: {prefix}-api-{suffix}
        $apiAppName = "km$resourceSuffix-api"
        $apiUrlNoProtocol = "$apiAppName.azurewebsites.net/api"
        $apiUrl = "https://$apiUrlNoProtocol"
        Write-Host "Predicted API URL: $apiUrl" -ForegroundColor Green
    }
    # Try Container Apps if Web App not found
    elseif ($containerApps) {
        Write-Host "Using Container App API URL..." -ForegroundColor Green
        $backendContainerApp = ($containerApps -split "`n") | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1
        if ($backendContainerApp) {
            $fqdn = az containerapp show --name $backendContainerApp --resource-group $resourceGroupName --query "properties.configuration.ingress.fqdn" -o tsv
            if ($fqdn) {
                $apiUrl = "https://$fqdn/api"
            }
        }
    }
    
    return $apiUrl
}

Write-Host "Starting complete end-to-end deployment" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan

# Always prompt for location with default
$promptedLocation = Get-AzureLocation -defaultLocation $location
$location = $promptedLocation
Write-Host "Using location: $location" -ForegroundColor Green

# Check if embedding capacity is too high (based on quota error)
if ($embeddingDeploymentCapacity -gt 70) {
    Write-Host "Warning: The requested embedding deployment capacity ($embeddingDeploymentCapacity) may exceed your quota." -ForegroundColor Yellow
    Write-Host "The recommended maximum is 70. Would you like to reduce it?" -ForegroundColor Yellow
    $reduceCapacity = Read-Host "Reduce capacity to 70? (y/n) [y]"
    
    if ([string]::IsNullOrWhiteSpace($reduceCapacity) -or $reduceCapacity.ToLower() -eq "y") {
        $embeddingDeploymentCapacity = 70
        Write-Host "Embedding deployment capacity reduced to $embeddingDeploymentCapacity" -ForegroundColor Green
    } else {
        Write-Host "Continuing with embedding deployment capacity of $embeddingDeploymentCapacity" -ForegroundColor Yellow
        Write-Host "Note: Deployment may fail if this exceeds your available quota." -ForegroundColor Yellow
    }
}

$resourceGroupName = ""

# Use AZD if specified (recommended approach)
if ($useAzd) {
    Write-Host "STEP 1: Deploying with AZD..." -ForegroundColor Green
    
    # Run azd up to deploy infrastructure and application
    Write-Host "Running 'azd up'..." -ForegroundColor Yellow
    azd up
    
    # Get resource group from AZD environment
    $azdEnv = azd env get-values 2>$null
    if ($LASTEXITCODE -eq 0) {
        $resourceGroupName = $azdEnv | Where-Object { $_ -match "AZURE_RESOURCE_GROUP=(.*)" } | ForEach-Object { $matches[1] }
        Write-Host "Resource group from AZD: $resourceGroupName" -ForegroundColor Green
    }
    
    # If AZD successful but we still need to fix Docker deployment issues
    Write-Host "STEP 2: Fixing container deployment issues..." -ForegroundColor Green
    
    # Steps from fix-app-deployment.ps1
    if ([string]::IsNullOrEmpty($resourceGroupName)) {
        # List and let user select
        $resourceGroups = az group list --query "[].{name:name, location:location}" --output json | ConvertFrom-Json
        Write-Host "Available resource groups:" -ForegroundColor Yellow
        for ($i = 0; $i -lt $resourceGroups.Count; $i++) {
            Write-Host "[$i] $($resourceGroups[$i].name) (Location: $($resourceGroups[$i].location))" -ForegroundColor White
        }
        
        $selection = Read-Host "Enter the number of the resource group to use"
        if ($selection -match '^\d+$' -and [int]$selection -ge 0 -and [int]$selection -lt $resourceGroups.Count) {
            $resourceGroupName = $resourceGroups[[int]$selection].name
            $location = $resourceGroups[[int]$selection].location
        } else {
            Write-Error "Invalid selection. Exiting."
            exit 1
        }
    }
}
else {
    # Step 1: Deploy backend first
    Write-Host "STEP 1: Deploying backend infrastructure..." -ForegroundColor Green

    if ($useExistingResourceGroup) {
        # List and let user select
        $resourceGroups = az group list --query "[].{name:name, location:location}" --output json | ConvertFrom-Json
        Write-Host "Available resource groups:" -ForegroundColor Yellow
        for ($i = 0; $i -lt $resourceGroups.Count; $i++) {
            Write-Host "[$i] $($resourceGroups[$i].name) (Location: $($resourceGroups[$i].location))" -ForegroundColor White
        }
        
        $selection = Read-Host "Enter the number of the resource group to use"
        if ($selection -match '^\d+$' -and [int]$selection -ge 0 -and [int]$selection -lt $resourceGroups.Count) {
            $resourceGroupName = $resourceGroups[[int]$selection].name
            $location = $resourceGroups[[int]$selection].location
        } else {
            Write-Error "Invalid selection. Exiting."
            exit 1
        }
    } else {
        # Create a random suffix for resource names
        $suffix = -join ((48..57) + (97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
        $resourceGroupName = "rg-$environmentName-$suffix"
        
        # Create the resource group if it doesn't exist
        Write-Host "Creating resource group: $resourceGroupName in $location" -ForegroundColor Green
        az group create --name $resourceGroupName --location $location
    }

    # Check if we have resource name conflicts and get valid names
    Write-Host "Checking resource name availability..." -ForegroundColor Yellow
    
    $basePrefix = "km"
    $initialSuffix = $resourceSuffix
    if ([string]::IsNullOrEmpty($initialSuffix)) {
        $initialSuffix = -join ((48..57) + (97..122) | Get-Random -Count 12 | ForEach-Object { [char]$_ })
    }
    
    $namesValid, $validSuffix, $kvName, $acrName = Get-ValidResourceNames -basePrefix $basePrefix -initialSuffix $initialSuffix -forcePurge:$forcePurgeKeyVault
    
    if (-not $namesValid) {
        Write-Error "Unable to find available resource names. Please try again with a different resource suffix."
        exit 1
    }
    
    # Update resourceSuffix for deployment
    $resourceSuffix = $validSuffix
    Write-Host "Using resource suffix: $resourceSuffix" -ForegroundColor Green
    Write-Host "Key Vault name will be: $kvName" -ForegroundColor Green
    Write-Host "Container Registry name will be: $acrName" -ForegroundColor Green

    # Deploy Bicep template
    Write-Host "Deploying Bicep template..." -ForegroundColor Green
    Push-Location "$PSScriptRoot\infra"

    # Create parameter string for bicep deployment with all the required parameters
    $bicepParams = @(
        "environmentName=$environmentName",
        "contentUnderstandingLocation=$contentUnderstandingLocation",
        "secondaryLocation=$secondaryLocation",
        "deploymentType=$deploymentType",
        "gptModelName=$gptModelName", 
        "gptDeploymentCapacity=$gptDeploymentCapacity",
        "embeddingModel=$embeddingModel",
        "embeddingDeploymentCapacity=$embeddingDeploymentCapacity",
        "imageTag=$imageTag",
        "resourceSuffix=$resourceSuffix"
    )

    $bicepParamsString = $bicepParams -join " "

    # Deploy main.bicep template with correct parameters
    Write-Host "Running: az deployment group create --resource-group $resourceGroupName --template-file main.bicep $bicepParamsString" -ForegroundColor Gray
    
    # Use a try/catch block to handle any deployment errors
    try {
        $deployCmd = "az deployment group create --resource-group $resourceGroupName --template-file main.bicep"
        foreach ($param in $bicepParams) {
            $deployCmd += " --parameters $param"
        }
        # Capture deployment outputs as JSON
        $deploymentOutputJson = Invoke-Expression "$deployCmd --output json" | ConvertFrom-Json
        
        if ($LASTEXITCODE -ne 0) {
            throw "Bicep deployment failed. See error message above."
        }
        
        # Extract ACR details from Bicep outputs
        $Bicep_ACR_NAME = $deploymentOutputJson.properties.outputs.ACR_NAME.value
        $Bicep_ACR_LOGIN_SERVER = $deploymentOutputJson.properties.outputs.ACR_LOGIN_SERVER.value
        
        Write-Host "ACR Name from Bicep: $Bicep_ACR_NAME" -ForegroundColor Green
        Write-Host "ACR Login Server from Bicep: $Bicep_ACR_LOGIN_SERVER" -ForegroundColor Green
    }
    catch {
        Write-Error "Error deploying Bicep template: $_"
        Write-Host "If deployment failed due to resource name conflicts, try again with a different resource suffix:" -ForegroundColor Yellow
        Write-Host "  .\deploy-all.ps1 -resourceSuffix ""$(Get-Random -Minimum 10000 -Maximum 99999)""" -ForegroundColor Yellow
        Write-Host "Or with force purge option for Key Vault:" -ForegroundColor Yellow
        Write-Host "  .\deploy-all.ps1 -forcePurgeKeyVault" -ForegroundColor Yellow
        Write-Host "If deployment failed due to quota limits, try with a lower capacity:" -ForegroundColor Yellow
        Write-Host "  .\deploy-all.ps1 -embeddingDeploymentCapacity 60" -ForegroundColor Yellow
        Pop-Location
        exit 1
    }
    
    # Return to original directory
    Pop-Location
}

# Verify resource group exists and continue with container fixes
$exists = az group exists --name $resourceGroupName
if ($exists -ne "true") {
    Write-Error "Resource group '$resourceGroupName' does not exist."
    exit 1
}

Write-Host "Using resource group: $resourceGroupName" -ForegroundColor Green

# Step 2: Get API URL from deployed backend
Write-Host "STEP 2: Getting API URL from deployed backend..." -ForegroundColor Green

# Get API URL first if we're using Web Apps
$apiUrl = Get-ApiUrl -resourceGroupName $resourceGroupName -apiApp $apiApp -containerApps $containerApps

if ([string]::IsNullOrEmpty($apiUrl)) {
    Write-Error "Failed to determine API URL. Cannot proceed with frontend build."
    exit 1
}

Write-Host "Using API URL for frontend build: $apiUrl" -ForegroundColor Green

# Step 3: Build and deploy frontend with the known API URL
Write-Host "STEP 3: Building and deploying frontend..." -ForegroundColor Green

# Frontend image - Two phase build
Write-Host "Building frontend image..." -ForegroundColor Yellow
$frontendPath = Join-Path (Get-Location) "src\frontend"
Push-Location $frontendPath

# Define image names with repository and tag
$frontendImageRepo = "frontend"
$backendImageRepo = "backend"

Write-Host "Image repository variables:" -ForegroundColor Yellow
Write-Host "frontendImageRepo: $frontendImageRepo" -ForegroundColor Yellow
Write-Host "imageTag: $imageTag" -ForegroundColor Yellow

# Build the frontend image with environment variables
Write-Host "Building frontend with API URL: $apiUrl" -ForegroundColor Yellow
$frontendBuildCmd = "az acr build --registry $acrName --image ""$frontendImageRepo`:$imageTag"" --file Dockerfile . --build-arg VITE_API_BASE_URL=""$apiUrl"""
Write-Host "Running: $frontendBuildCmd" -ForegroundColor Gray
Invoke-Expression $frontendBuildCmd

if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to build frontend image. Check the build logs for details."
    Pop-Location
    exit 1
}

# Return to root directory
Pop-Location

# Build the backend image
Write-Host "Building backend image..." -ForegroundColor Yellow
$backendPath = Join-Path (Get-Location) "src\api"
Push-Location $backendPath

$backendBuildCmd = "az acr build --registry $acrName --image ""$backendImageRepo`:$imageTag"" --file ApiApp.Dockerfile ."
Write-Host "Running: $backendBuildCmd" -ForegroundColor Gray
Invoke-Expression $backendBuildCmd

if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to build backend image. Check the build logs for details."
    Pop-Location
    exit 1
}

Pop-Location

# Step 4: Deploy frontend to Azure
Write-Host "STEP 4: Deploying frontend to Azure..." -ForegroundColor Green

# Update frontend app configuration
if ($frontendApp) {
    Write-Host "Updating frontend app ($frontendApp) configuration..." -ForegroundColor Yellow
    
    $frontendWebAppCmd = "az webapp config container set --name $frontendApp --resource-group $resourceGroupName " + `
        "--docker-custom-image-name ""$fullFrontendImageName"" " + `
        "--docker-registry-server-url ""https://$acrLoginServer"" " + `
        "--docker-registry-server-user $acrUsername " + `
        "--docker-registry-server-password $acrPassword"
    
    Invoke-Expression $frontendWebAppCmd
    
    Write-Host "Frontend app configuration updated." -ForegroundColor Green
    
    Write-Host "Restarting frontend app ($frontendApp)..." -ForegroundColor Yellow
    az webapp restart --name $frontendApp --resource-group $resourceGroupName
}

# Build and push Docker images to Container Registry
Write-Host "Building and pushing Docker images..." -ForegroundColor Green

# Full image names for App Service configuration - using PowerShell string formatting to avoid linter issues
$fullFrontendImageName = "{0}/{1}:{2}" -f $acrLoginServer, $frontendImageRepo, $imageTag
$fullBackendImageName = "{0}/{1}:{2}" -f $acrLoginServer, $backendImageRepo, $imageTag

Write-Host "Full Frontend Image: $fullFrontendImageName" -ForegroundColor Green
Write-Host "Full Backend Image: $fullBackendImageName" -ForegroundColor Green

# Update App Configuration
Write-Host "Configuring application settings..." -ForegroundColor Green
if (Test-Path "$PSScriptRoot\infra\update-app-configuration.ps1") {
    & "$PSScriptRoot\infra\update-app-configuration.ps1" -resourceGroupName $resourceGroupName
} else {
    Write-Host "update-app-configuration.ps1 not found, skipping app configuration." -ForegroundColor Yellow
}

# Update Container Configuration
Write-Host "Updating Container Configuration..." -ForegroundColor Green

# Check for Web Apps first
$webApps = az webapp list --resource-group $resourceGroupName --query "[].name" -o tsv
$containerAppsExist = $false

if ([string]::IsNullOrEmpty($webApps)) {
    Write-Host "No web apps found in resource group $resourceGroupName. Looking for Container Apps..." -ForegroundColor Yellow
    
    # Check for Container Apps instead
    $containerApps = az containerapp list --resource-group $resourceGroupName --query "[].name" -o tsv
    if (![string]::IsNullOrEmpty($containerApps)) {
        Write-Host "Found Container Apps. Updating Container Apps configuration..." -ForegroundColor Yellow
        $containerAppsExist = $true
        
        # For Container Apps, typically handled through the revision process
        # This is usually managed by Azure during deployment, but we can force an update
        $frontendContainerApp = ($containerApps -split "`n") | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
        $backendContainerApp = ($containerApps -split "`n") | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1
        
        if ($frontendContainerApp) {
            Write-Host "Updating frontend Container App: $frontendContainerApp" -ForegroundColor Yellow
            $frontendContainerCmd = "az containerapp update --name $frontendContainerApp --resource-group $resourceGroupName --image ""$fullFrontendImageName"""
            Invoke-Expression $frontendContainerCmd
        }
        
        if ($backendContainerApp) {
            Write-Host "Updating backend Container App: $backendContainerApp" -ForegroundColor Yellow
            $backendContainerCmd = "az containerapp update --name $backendContainerApp --resource-group $resourceGroupName --image ""$fullBackendImageName"""
            Invoke-Expression $backendContainerCmd
        }
    }
}

if (!$containerAppsExist -and ![string]::IsNullOrEmpty($webApps)) {
    $frontendApp = ($webApps -split "`n") | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
    $apiApp = ($webApps -split "`n") | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1
    
    if ($frontendApp) {
        Write-Host "Updating frontend app ($frontendApp) configuration..." -ForegroundColor Yellow
        
        $frontendWebAppCmd = "az webapp config container set --name $frontendApp --resource-group $resourceGroupName " + `
            "--docker-custom-image-name ""$fullFrontendImageName"" " + `
            "--docker-registry-server-url ""https://$acrLoginServer"" " + `
            "--docker-registry-server-user $acrUsername " + `
            "--docker-registry-server-password $acrPassword"
        
        Invoke-Expression $frontendWebAppCmd
        
        Write-Host "Frontend app configuration updated." -ForegroundColor Green
        
        # Re-apply the API base URL settings
        Write-Host "Re-applying API base URL settings..." -ForegroundColor Yellow
        $apiUrlNoProtocol = "$apiApp.azurewebsites.net/api"
        az webapp config appsettings set --name $frontendApp --resource-group $resourceGroupName --settings `
            APP_API_BASE_URL="$apiUrlNoProtocol" `
            REACT_APP_API_BASE_URL="https://$apiUrlNoProtocol" `
            VITE_API_BASE_URL="https://$apiUrlNoProtocol"
        
        Write-Host "Restarting frontend app ($frontendApp)..." -ForegroundColor Yellow
        az webapp restart --name $frontendApp --resource-group $resourceGroupName
    }
    
    if ($apiApp) {
        Write-Host "Updating backend app ($apiApp) configuration..." -ForegroundColor Yellow
        
        $backendWebAppCmd = "az webapp config container set --name $apiApp --resource-group $resourceGroupName " + `
            "--docker-custom-image-name ""$fullBackendImageName"" " + `
            "--docker-registry-server-url ""https://$acrLoginServer"" " + `
            "--docker-registry-server-user $acrUsername " + `
            "--docker-registry-server-password $acrPassword"
        
        Invoke-Expression $backendWebAppCmd
        
        Write-Host "Backend app configuration updated." -ForegroundColor Green
        
        Write-Host "Restarting backend app ($apiApp)..." -ForegroundColor Yellow
        az webapp restart --name $apiApp --resource-group $resourceGroupName
    }
}

# Display summary information
$frontendUrl = ""
$apiUrl = ""

if ($containerAppsExist) {
    $frontendContainerApp = ($containerApps -split "`n") | Where-Object { $_ -like "*-app*" -or $_ -like "*-frontend*" -or $_ -like "*-web*" } | Select-Object -First 1
    $backendContainerApp = ($containerApps -split "`n") | Where-Object { $_ -like "*-api*" -or $_ -like "*-backend*" } | Select-Object -First 1
    
    if ($frontendContainerApp) {
        $frontendUrl = az containerapp show --name $frontendContainerApp --resource-group $resourceGroupName --query "properties.configuration.ingress.fqdn" -o tsv
    }
    
    if ($backendContainerApp) {
        $apiUrl = az containerapp show --name $backendContainerApp --resource-group $resourceGroupName --query "properties.configuration.ingress.fqdn" -o tsv
    }
} else {
    if ($frontendApp) {
        $frontendUrl = az webapp show --name $frontendApp --resource-group $resourceGroupName --query "defaultHostName" -o tsv
    }
    
    if ($apiApp) {
        $apiUrl = az webapp show --name $apiApp --resource-group $resourceGroupName --query "defaultHostName" -o tsv
    }
}

Write-Host "`nDeployment Complete!" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "Resource Group: $resourceGroupName" -ForegroundColor Green
Write-Host "Location: $location" -ForegroundColor Green
if (![string]::IsNullOrEmpty($frontendUrl)) {
    Write-Host "Frontend URL: https://$frontendUrl" -ForegroundColor Green
}
if (![string]::IsNullOrEmpty($apiUrl)) {
    Write-Host "API URL: https://$apiUrl/api" -ForegroundColor Green
}
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "You can now access your deployed application at the URL above." -ForegroundColor Cyan 
Write-Host ""
Write-Host "Usage:" -ForegroundColor Yellow
Write-Host "  To deploy with azd (recommended): .\deploy-all.ps1 -useAzd" -ForegroundColor Yellow
Write-Host "  To deploy with Bicep directly: .\deploy-all.ps1" -ForegroundColor Yellow
Write-Host "  To force purge existing Key Vault: .\deploy-all.ps1 -forcePurgeKeyVault" -ForegroundColor Yellow
Write-Host "  To use a custom resource suffix: .\deploy-all.ps1 -resourceSuffix ""custom123""" -ForegroundColor Yellow
Write-Host "  To use reduced embedding capacity: .\deploy-all.ps1 -embeddingDeploymentCapacity 60" -ForegroundColor Yellow 