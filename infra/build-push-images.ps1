# #!/usr/bin/env pwsh
# # build-push-images.ps1 - Script to build and push Docker images to ACR

# param(
#     [Parameter(Mandatory=$true)]
#     [string]$resourceGroupName,
#     [string]$imageTag = "latest",
#     [switch]$skipBuild,
#     [switch]$skipPush
# )

# # Check if Docker is installed and running
# try {
#     $dockerInfo = docker info
#     Write-Host "Docker is running."
# } catch {
#     Write-Error "Docker is not running or not properly installed. Please start Docker and try again."
#     exit 1
# }

# # Get ACR login server
# Write-Host "Getting ACR information from resource group $resourceGroupName..."
# $acr = az acr list --resource-group $resourceGroupName --query "[0].{name:name, loginServer:loginServer}" | ConvertFrom-Json
# if (-not $acr) {
#     Write-Error "No Azure Container Registry found in resource group $resourceGroupName."
#     exit 1
# }

# Write-Host "Using ACR: $($acr.name) ($($acr.loginServer))"

# # Login to ACR
# Write-Host "Logging in to ACR..."
# az acr login --name $acr.name

# # Define image names
# $frontendImageName = "$($acr.loginServer)/km-app:$imageTag"
# $apiImageName = "$($acr.loginServer)/km-api:$imageTag"

# # Set the current directory to the repository root
# $repoRoot = git rev-parse --show-toplevel 2>$null
# if (-not $repoRoot) {
#     # If not in a git repo, use relative path
#     $repoRoot = Join-Path (Get-Location) ".." -Resolve
# }

# # Build and push frontend image
# if (-not $skipBuild) {
#     Write-Host "Building frontend Docker image..."
#     $frontendPath = Join-Path $repoRoot "src/frontend"
#     docker build -t $frontendImageName -f "$frontendPath/Dockerfile" $frontendPath
# }

# if (-not $skipPush) {
#     Write-Host "Pushing frontend Docker image to ACR..."
#     docker push $frontendImageName
# }

# # Build and push API image
# if (-not $skipBuild) {
#     Write-Host "Building API Docker image..."
#     $apiPath = Join-Path $repoRoot "src/api"
#     docker build -t $apiImageName -f "$apiPath/ApiApp.Dockerfile" $apiPath
# }

# if (-not $skipPush) {
#     Write-Host "Pushing API Docker image to ACR..."
#     docker push $apiImageName
# }

# Write-Host "Docker images built and pushed successfully."
# Write-Host "Frontend image: $frontendImageName"
# Write-Host "API image: $apiImageName"

# # Save image info for later use
# $imageInfo = @{
#     frontendImage = $frontendImageName
#     apiImage = $apiImageName
#     imageTag = $imageTag
# } | ConvertTo-Json

# $imageInfoPath = Join-Path (Get-Location) "image-info.json"
# $imageInfo | Out-File -FilePath $imageInfoPath -Encoding utf8
# Write-Host "Image information saved to $imageInfoPath" 