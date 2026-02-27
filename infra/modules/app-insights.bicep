// ---------------------------------------------------------------------------
// Application Insights (workspace-based) — the central telemetry sink for
// requests, dependencies, exceptions, custom events/metrics, and logs.
// ---------------------------------------------------------------------------

@description('Resource name for Application Insights')
param name string

@description('Azure region')
param location string

@description('Resource ID of the backing Log Analytics workspace')
param logAnalyticsWorkspaceId string

resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: name
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalyticsWorkspaceId
    IngestionMode: 'LogAnalytics'
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
    RetentionInDays: 90
    SamplingPercentage: 100
    DisableIpMasking: false
    DisableLocalAuth: false
  }
}

@description('Application Insights connection string (used by the SDK)')
output connectionString string = appInsights.properties.ConnectionString

@description('Application Insights instrumentation key')
output instrumentationKey string = appInsights.properties.InstrumentationKey

@description('Resource ID of the Application Insights component')
output id string = appInsights.id
