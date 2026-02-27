// ---------------------------------------------------------------------------
// App Service — Linux Plan + .NET 8 Web App
// Configured with Application Insights auto-instrumentation via app settings.
// ---------------------------------------------------------------------------

@description('Base name used to derive resource names')
param name string

@description('Azure region')
param location string

@description('Application Insights connection string')
param appInsightsConnectionString string

@description('App Service Plan SKU name')
param skuName string = 'B1'

// --- App Service Plan (Linux) --------------------------------------------

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${name}-plan'
  location: location
  kind: 'linux'
  sku: {
    name: skuName
    tier: skuName == 'F1' ? 'Free' : skuName == 'B1' ? 'Basic' : 'Standard'
  }
  properties: {
    reserved: true // true = Linux
  }
}

// --- Web App (Linux, .NET 8) ---------------------------------------------

resource webApp 'Microsoft.Web/sites@2023-12-01' = {
  name: name
  location: location
  kind: 'app,linux'
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|8.0'
      appSettings: [
        {
          name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
          value: appInsightsConnectionString
        }
        {
          name: 'ApplicationInsightsAgent_EXTENSION_VERSION'
          value: '~3'
        }
        {
          name: 'ASPNETCORE_ENVIRONMENT'
          value: 'Production'
        }
      ]
    }
  }
}

@description('Default hostname of the Linux web app')
output hostname string = webApp.properties.defaultHostName

@description('Name of the Linux web app resource')
output appName string = webApp.name

@description('Resource ID of the Linux web app')
output id string = webApp.id
