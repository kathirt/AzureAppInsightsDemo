using 'main.bicep'

// ===========================================================================
// Default parameter values for the App Insights Demo.
// Override these when deploying to different environments.
//
// Usage:
//   az deployment group create \
//     --resource-group rg-appinsights-demo \
//     --template-file infra/main.bicep \
//     --parameters infra/main.bicepparam
// ===========================================================================

param environmentName = 'demo'
param alertEmailAddress = 'admin@contoso.com'
param appServiceSkuName = 'S1'
