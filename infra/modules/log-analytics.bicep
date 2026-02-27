// ---------------------------------------------------------------------------
// Log Analytics Workspace — required backing store for workspace-based
// Application Insights (the only option for new AI resources).
// ---------------------------------------------------------------------------

@description('Resource name for the Log Analytics workspace')
param name string

@description('Azure region')
param location string

@description('Log retention in days (30-730)')
@minValue(30)
@maxValue(730)
param retentionInDays int = 30

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: name
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: retentionInDays
  }
}

@description('Resource ID of the Log Analytics workspace')
output id string = logAnalytics.id

@description('Name of the Log Analytics workspace')
output workspaceName string = logAnalytics.name
