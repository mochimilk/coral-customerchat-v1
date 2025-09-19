param imageTag string
param applicationInsightsId string
param solutionName string
@secure()
param appSettings object = {}
param appServicePlanId string
param frontendImageBaseName string = 'frontend'
param acrLoginServer string = ''

// Registry name should match the one in main.bicep
var registryName = '${solutionName}registry'
var name = '${solutionName}-app'

// Get credentials for the container registry
resource registry 'Microsoft.ContainerRegistry/registries@2019-05-01' existing = {
  name: registryName
}

// Determine the login server - use parameter if provided, otherwise use registry reference
var loginServer = !empty(acrLoginServer) ? acrLoginServer : registry.properties.loginServer

// Use a simplified Linux FX Version format with registry login credentials
var dockerImageReference = 'DOCKER|${loginServer}/${frontendImageBaseName}:${imageTag}'

module appService 'deploy_app_service.bicep' = {
  name: '${name}-app-module'
  params: {
    solutionName: name
    appServicePlanId: appServicePlanId
    appImageName: dockerImageReference
    serviceName: 'frontend'
    tags: {
      application: 'frontend'
    }
    appSettings: union(
      appSettings,
      {
        APPINSIGHTS_INSTRUMENTATIONKEY: reference(applicationInsightsId, '2015-05-01').InstrumentationKey
        DOCKER_REGISTRY_SERVER_URL: 'https://${loginServer}'
        DOCKER_REGISTRY_SERVER_USERNAME: registry.listCredentials().username
        DOCKER_REGISTRY_SERVER_PASSWORD: registry.listCredentials().passwords[0].value
      }
    )
  }
}

output appUrl string = appService.outputs.appUrl
