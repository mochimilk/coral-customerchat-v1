# Coral UI Components - Deployment Guide

This document provides instructions for deploying the Coral UI Components application to Azure.

## Prerequisites

- Azure CLI installed and configured
- PowerShell 7+ (pwsh)
- Docker installed and running locally
- Git (optional, for repository management)

## Deployment Options

### Option 1: Full Automated Deployment

For a complete deployment of all components, run the master script:

```powershell
./deploy-all.ps1
```

This script will:
1. Deploy the Azure infrastructure using Bicep templates
2. Build and push Docker images to Azure Container Registry
3. Display the deployment summary and URLs

#### Parameters

| Parameter | Description | Default |
| --- | --- | --- |
| environmentName | Name of the environment | coral-dev |
| location | Primary location for resources | eastus |
| contentUnderstandingLocation | Location for Content Understanding | swedencentral |
| secondaryLocation | Secondary location for databases | eastus2 |
| imageTag | Tag for Docker images | latest |
| useExistingResourceGroup | Use an existing resource group | false |
| skipBuild | Skip building Docker images | false |
| skipPush | Skip pushing Docker images | false |
| skipInfra | Skip infrastructure deployment | false |

Example with parameters:
```powershell
./deploy-all.ps1 -environmentName "coral-prod" -location "westus2" -useExistingResourceGroup
```

### Option 2: Step-by-Step Manual Deployment

If you prefer to deploy in separate steps:

#### Step 1: Deploy Infrastructure

```powershell
./infra/deploy.ps1 -environmentName "coral-dev" -location "eastus"
```

#### Step 2: Build and Push Docker Images

```powershell
./infra/build-push-images.ps1 -resourceGroupName "your-resource-group" -imageTag "v1.0"
```

## Troubleshooting

### Docker Issues

If you encounter Docker-related issues:

1. Ensure Docker Desktop is running
2. Try restarting Docker
3. Run `docker info` to verify Docker is working properly
4. Check Docker permissions (may need admin rights)

### Deployment Failures

If deployment fails:

1. Check the Azure activity logs in the Azure Portal
2. Review the error messages in the PowerShell terminal
3. Check the resource group for any partially deployed resources
4. Verify your Azure permissions (need Contributor role)

## Post-Deployment

After successful deployment:

1. Access your frontend application at the URL provided in the deployment summary
2. Access your API at the provided API URL
3. Monitor the application using Azure Application Insights
4. Check logs in Azure Log Analytics

## Clean Up Resources

To delete all resources when no longer needed:

```powershell
az group delete --name your-resource-group-name --yes --no-wait
```

## Additional Resources

- [Azure Bicep Documentation](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Container Apps Documentation](https://learn.microsoft.com/en-us/azure/container-apps/)
- [Docker Documentation](https://docs.docker.com/) 