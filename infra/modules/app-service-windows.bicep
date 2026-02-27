// ---------------------------------------------------------------------------
// App Service — Windows Plan + .NET 8 Web App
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

// --- App Service Plan (Windows) ------------------------------------------

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: '${name}-plan'
  location: location
  kind: 'app'
  sku: {
    name: skuName
    tier: skuName == 'F1' ? 'Free' : skuName == 'B1' ? 'Basic' : 'Standard'
  }
  properties: {
    reserved: false // false = Windows
  }
}

// --- Web App (Windows, .NET 8) -------------------------------------------

resource webApp 'Microsoft.Web/sites@2023-12-01' = {
  name: name
  location: location
  properties: {
    serverFarmId: plan.id
    httpsOnly: true
    siteConfig: {
      netFrameworkVersion: 'v8.0'
      metadata: [
        { name: 'CURRENT_STACK', value: 'dotnet' }
      ]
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
          name: 'XDT_MicrosoftApplicationInsights_Mode'
          value: 'Recommended'
        }
        {
          name: 'ASPNETCORE_ENVIRONMENT'
          value: 'Production'
        }
      ]
    }
  }
}

@description('Default hostname of the Windows web app')
output hostname string = webApp.properties.defaultHostName

@description('Name of the Windows web app resource')
output appName string = webApp.name

@description('Resource ID of the Windows web app')
output id string = webApp.id
