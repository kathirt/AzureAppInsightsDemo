// ---------------------------------------------------------------------------
// Alerts & Action Group — metric-based alerts that fire when the demo app
// shows degraded performance or elevated failure rates.
// ---------------------------------------------------------------------------

@description('Base name prefix for alert resources')
param namePrefix string

@description('Email address that receives alert notifications')
param alertEmailAddress string

@description('Resource ID of the Application Insights component to monitor')
param appInsightsId string

// --- Action Group ---------------------------------------------------------

resource actionGroup 'Microsoft.Insights/actionGroups@2023-09-01-preview' = {
  name: '${namePrefix}-action-group'
  location: 'global'
  properties: {
    groupShortName: 'DemoAlerts'
    enabled: true
    emailReceivers: [
      {
        name: 'DemoAdmin'
        emailAddress: alertEmailAddress
        useCommonAlertSchema: true
      }
    ]
  }
}

// --- Alert 1: High Response Time (> 3 seconds avg over 5 min) ------------

resource alertResponseTime 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-alert-high-response-time'
  location: 'global'
  properties: {
    description: 'Alert when average server response time exceeds 3 seconds'
    severity: 2
    enabled: true
    scopes: [appInsightsId]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'HighResponseTime'
          metricName: 'requests/duration'
          metricNamespace: 'microsoft.insights/components'
          operator: 'GreaterThan'
          threshold: 3000
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      { actionGroupId: actionGroup.id }
    ]
  }
}

// --- Alert 2: High Failure Rate (> 10 failed requests in 5 min) ----------

resource alertFailureRate 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-alert-high-failure-rate'
  location: 'global'
  properties: {
    description: 'Alert when failed request count exceeds 10 in a 5-minute window'
    severity: 2
    enabled: true
    scopes: [appInsightsId]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'HighFailureCount'
          metricName: 'requests/failed'
          metricNamespace: 'microsoft.insights/components'
          operator: 'GreaterThan'
          threshold: 10
          timeAggregation: 'Count'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      { actionGroupId: actionGroup.id }
    ]
  }
}

// --- Alert 3: Exception Spike (> 5 exceptions in 5 min) ------------------

resource alertExceptions 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${namePrefix}-alert-exception-spike'
  location: 'global'
  properties: {
    description: 'Alert when exception count exceeds 5 in a 5-minute window'
    severity: 1
    enabled: true
    scopes: [appInsightsId]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'ExceptionSpike'
          metricName: 'exceptions/count'
          metricNamespace: 'microsoft.insights/components'
          operator: 'GreaterThan'
          threshold: 5
          timeAggregation: 'Count'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: [
      { actionGroupId: actionGroup.id }
    ]
  }
}
