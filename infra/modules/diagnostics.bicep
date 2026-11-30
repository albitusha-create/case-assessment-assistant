// Resource logs for the data and AI services, sent to the existing Log
// Analytics workspace (landing zone check M-R4). Only the `allLogs` group is
// collected: platform metrics are already in Azure Monitor at no cost, and
// sending them again would only add ingestion. Azure OpenAI request logs hold
// metadata (caller, deployment, status, tokens), not prompt or response text.
param logAnalyticsId string
param foundryName string
param docIntelName string
param searchName string
param cosmosName string
param keyVaultName string
param storageName string

var settings = {
  workspaceId: logAnalyticsId
  logs: [ { categoryGroup: 'allLogs', enabled: true } ]
}

resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' existing = { name: foundryName }
resource docintel 'Microsoft.CognitiveServices/accounts@2024-10-01' existing = { name: docIntelName }
resource search 'Microsoft.Search/searchServices@2023-11-01' existing = { name: searchName }
resource cosmos 'Microsoft.DocumentDB/databaseAccounts@2024-11-15' existing = { name: cosmosName }
resource vault 'Microsoft.KeyVault/vaults@2023-07-01' existing = { name: keyVaultName }
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' existing = { name: storageName }
resource blobs 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' existing = {
  parent: storage
  name: 'default'
}

resource foundryLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: foundry
  name: 'to-log-analytics'
  properties: settings
}

resource docintelLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: docintel
  name: 'to-log-analytics'
  properties: settings
}

resource searchLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: search
  name: 'to-log-analytics'
  properties: settings
}

resource cosmosLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: cosmos
  name: 'to-log-analytics'
  properties: settings
}

resource vaultLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: vault
  name: 'to-log-analytics'
  properties: settings
}

// Storage logs live on the blob service, not on the account.
resource blobLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  scope: blobs
  name: 'to-log-analytics'
  properties: settings
}
