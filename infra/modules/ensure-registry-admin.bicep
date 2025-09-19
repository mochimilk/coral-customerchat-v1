@description('Name of the Azure Container Registry')
param registryName string

@description('Resource group where the registry is located')
param resourceGroupName string

// This is a deployment script that ensures the container registry has admin enabled
resource adminEnabler 'Microsoft.Resources/deploymentScripts@2020-10-01' = {
  name: '${registryName}-enable-admin'
  location: resourceGroup().location
  kind: 'AzureCLI'
  properties: {
    azCliVersion: '2.40.0'
    retentionInterval: 'P1D'
    scriptContent: '''
      #!/bin/bash
      set -e
      
      # Parameters
      registryName="$1"
      resourceGroupName="$2"
      
      # Check if admin is enabled
      adminEnabled=$(az acr show --name "$registryName" --resource-group "$resourceGroupName" --query "adminUserEnabled" -o tsv)
      
      if [ "$adminEnabled" != "true" ]; then
        echo "Admin user not enabled. Enabling..."
        az acr update --name "$registryName" --resource-group "$resourceGroupName" --admin-enabled true
        adminEnabled=$(az acr show --name "$registryName" --resource-group "$resourceGroupName" --query "adminUserEnabled" -o tsv)
        
        if [ "$adminEnabled" != "true" ]; then
          echo "Failed to enable admin user after attempt" >&2
          exit 1
        fi
      fi
      
      # Get credentials
      credentials=$(az acr credential show --name "$registryName" --resource-group "$resourceGroupName")
      username=$(echo "$credentials" | jq -r '.username')
      password=$(echo "$credentials" | jq -r '.passwords[0].value')
      
      # Output the credentials
      echo "{\"username\": \"$username\", \"password\": \"$password\"}" > $AZ_SCRIPTS_OUTPUT_PATH
    '''
    arguments: ['${registryName}', '${resourceGroupName}']
    timeout: 'PT10M'
    cleanupPreference: 'OnSuccess'
  }
}

// Return the registry credentials
output username string = string(adminEnabler.properties.outputs.username)
output password string = string(adminEnabler.properties.outputs.password) 
