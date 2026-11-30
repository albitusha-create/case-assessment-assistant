// Built-in Azure Policy definitions assigned to the resource group in audit
// mode (landing zone checks G-R1 and G-R5). Audit only reports: it never
// blocks a deployment and costs nothing. Results show in the portal under
// Policy > Compliance a while after assignment.
//
// Two groups:
// - Controls this build already meets (keyless auth, RBAC vault, resource
//   logs, approved models). They should show as compliant.
// - Controls it knowingly does not meet yet (public network access, Search in
//   a second region). They show as non-compliant on purpose: the reference
//   build uses public endpoints with Entra auth to stay within a trial budget.
//
// In an enterprise these would be assigned once at a management group by the
// platform team, then moved from Audit to Deny after reviewing the results.
targetScope = 'resourceGroup'

@description('Model publishers allowed for Foundry model deployments.')
param allowedModelPublishers array = [ 'OpenAI' ]

var definitions = [
  // Already met
  { key: 'ai-local-auth', id: '71ef260a-8f18-47b7-abcb-62d0673d94dc', name: 'AI services: key access disabled', params: {} }
  { key: 'search-local-auth', id: '6300012e-e9a4-4649-b41f-a85f5c43be91', name: 'AI Search: local auth disabled', params: {} }
  { key: 'cosmos-local-auth', id: '5450f5bd-9c72-4390-a9c4-a7aba4edfdd2', name: 'Cosmos DB: local auth disabled', params: {} }
  { key: 'storage-shared-key', id: '8c6a50c6-9ffd-4ae7-986f-5fa6111f9a54', name: 'Storage: shared key access disabled', params: {} }
  { key: 'kv-rbac', id: '12d4fa5e-1f9f-4c21-97a9-b99b3c6611b5', name: 'Key Vault: RBAC permission model', params: {} }
  { key: 'ai-diag-logs', id: '1b4d1c4e-934c-4703-944c-27c82c06bebb', name: 'AI services: resource logs enabled', params: {} }
  {
    key: 'approved-models'
    id: 'aafe3651-cb78-4f68-9f81-e7e41509110f'
    name: 'Foundry: approved model publishers only'
    params: { allowedPublishers: { value: allowedModelPublishers } }
  }
  // Known gaps
  { key: 'ai-network', id: '037eea7a-bd0a-46c5-9a66-03aea78705d3', name: 'AI services: network access restricted', params: {} }
  { key: 'search-pna', id: 'ee980b6d-0eca-4501-8d54-f6290fd512c3', name: 'AI Search: public network access disabled', params: {} }
  { key: 'cosmos-pna', id: '797b37f7-06b8-444c-b1ad-fc62867f335a', name: 'Cosmos DB: public network access disabled', params: {} }
  { key: 'storage-pna', id: 'b2982f36-99f2-4db5-8eff-283140c09693', name: 'Storage: public network access disabled', params: {} }
  { key: 'kv-pna', id: '405c5871-3e91-4644-8a63-58e19d68ff5b', name: 'Key Vault: public network access disabled', params: {} }
  { key: 'same-region', id: '0a914e76-4921-4c19-b460-a2d36003525a', name: 'Resources in the resource group region', params: {} }
]

resource assignments 'Microsoft.Authorization/policyAssignments@2024-04-01' = [for d in definitions: {
  name: 'caa-${d.key}'
  properties: {
    displayName: 'caa (audit): ${d.name}'
    policyDefinitionId: tenantResourceId('Microsoft.Authorization/policyDefinitions', d.id)
    parameters: d.params
    enforcementMode: 'Default'
  }
}]
