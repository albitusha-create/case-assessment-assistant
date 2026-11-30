// Baseline health alerts (landing zone check M-R2), emailed to the same
// address as the budget alert. Each rule watches one time series, which costs
// about $0.10 a month. skipMetricValidation lets the rules deploy before the
// resources have emitted their first data point.
param tags object
param contactEmail string
param webAppName string
param foundryName string

resource web 'Microsoft.App/containerApps@2024-03-01' existing = { name: webAppName }
resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = { name: foundryName }

resource owner 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-caa-owner'
  location: 'global'
  tags: tags
  properties: {
    groupShortName: 'caa-owner'
    enabled: true
    emailReceivers: [ { name: 'owner', emailAddress: contactEmail, useCommonAlertSchema: true } ]
  }
}

// The app is failing: more than 5 server errors in 15 minutes.
resource webErrors 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-caa-web-5xx'
  location: 'global'
  tags: tags
  properties: {
    description: 'Web app returned more than 5 server errors (5xx) in 15 minutes.'
    severity: 2
    enabled: true
    scopes: [ web.id ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'server-errors'
          metricNamespace: 'Microsoft.App/containerApps'
          metricName: 'Requests'
          dimensions: [ { name: 'statusCodeCategory', operator: 'Include', values: [ '5xx' ] } ]
          operator: 'GreaterThan'
          threshold: 5
          timeAggregation: 'Total'
          skipMetricValidation: true
        }
      ]
    }
    actions: [ { actionGroupId: owner.id } ]
  }
}

// The model deployments are out of quota: more than 10 throttled (429)
// requests in 15 minutes. The fix is more capacity, a second deployment
// behind the AI gateway, or a lower per-caller token limit.
resource modelThrottling 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-caa-model-429'
  location: 'global'
  tags: tags
  properties: {
    description: 'Model requests were throttled (HTTP 429) more than 10 times in 15 minutes.'
    severity: 3
    enabled: true
    scopes: [ foundry.id ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    autoMitigate: true
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'throttled'
          metricNamespace: 'Microsoft.CognitiveServices/accounts'
          metricName: 'AzureOpenAIRequests'
          dimensions: [ { name: 'StatusCode', operator: 'Include', values: [ '429' ] } ]
          operator: 'GreaterThan'
          threshold: 10
          timeAggregation: 'Total'
          skipMetricValidation: true
        }
      ]
    }
    actions: [ { actionGroupId: owner.id } ]
  }
}
