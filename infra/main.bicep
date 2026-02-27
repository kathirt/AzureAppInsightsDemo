// ===========================================================================
// main.bicep — App Insights Demo Infrastructure
//
// Deploys:
//   • Log Analytics Workspace
//   • Application Insights (workspace-based)
//   • App Service Plan + Web App (Windows, .NET 8)
//   • App Service Plan + Web App (Linux, .NET 8)
//   • Action Group + Metric Alerts (response time, failures, exceptions)
//
// Usage:
//   az deployment group create \
//     --resource-group rg-appinsights-demo \
//     --template-file infra/main.bicep \
//     --parameters infra/main.bicepparam
// ===========================================================================

targetScope = 'resourceGroup'

// --- Parameters -----------------------------------------------------------

@description('Azure region for all resources')
param location string = resourceGroup().location

@description('Environment name used as a naming prefix (e.g. "demo", "dev")')
@minLength(2)
@maxLength(10)
param environmentName string = 'demo'

@description('Email address for alert notifications')
param alertEmailAddress string = 'admin@contoso.com'

@description('App Service Plan SKU (B1 = Basic, S1 = Standard, F1 = Free)')
@allowed(['F1', 'B1', 'S1'])
param appServiceSkuName string = 'B1'

// --- Naming convention ----------------------------------------------------

var prefix = 'appinsights-${environmentName}'

// --- Modules --------------------------------------------------------------

module logAnalytics 'modules/log-analytics.bicep' = {
  name: 'log-analytics'
  params: {
    name: '${prefix}-law'
    location: location
    retentionInDays: 30
  }
}

module appInsights 'modules/app-insights.bicep' = {
  name: 'app-insights'
  params: {
    name: '${prefix}-ai'
    location: location
    logAnalyticsWorkspaceId: logAnalytics.outputs.id
  }
}

module appServiceWindows 'modules/app-service-windows.bicep' = {
  name: 'app-service-windows'
  params: {
    name: '${prefix}-win'
    location: location
    appInsightsConnectionString: appInsights.outputs.connectionString
    skuName: appServiceSkuName
  }
}

module appServiceLinux 'modules/app-service-linux.bicep' = {
  name: 'app-service-linux'
  params: {
    name: '${prefix}-linux'
    location: location
    appInsightsConnectionString: appInsights.outputs.connectionString
    skuName: appServiceSkuName
  }
}

module alerts 'modules/alerts.bicep' = {
  name: 'alerts'
  params: {
    namePrefix: prefix
    alertEmailAddress: alertEmailAddress
    appInsightsId: appInsights.outputs.id
  }
}

// --- Outputs (used by CI/CD pipeline) ------------------------------------

@description('Windows App Service name (for deployment target)')
output windowsAppName string = appServiceWindows.outputs.appName

@description('Linux App Service name (for deployment target)')
output linuxAppName string = appServiceLinux.outputs.appName

@description('Windows App Service default hostname')
output windowsHostname string = appServiceWindows.outputs.hostname

@description('Linux App Service default hostname')
output linuxHostname string = appServiceLinux.outputs.hostname

@description('Application Insights connection string')
output appInsightsConnectionString string = appInsights.outputs.connectionString
