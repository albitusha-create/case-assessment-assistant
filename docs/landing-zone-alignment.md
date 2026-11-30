# Alignment with the Azure AI Landing Zone

The [Azure AI Landing Zone](https://github.com/Azure/AI-Landing-Zones) is Microsoft's reference for running AI apps and agents in production. It is an *application* landing zone: the workload layer that a platform team's hub (firewall, private DNS, Bastion, organization-wide policy) connects to. This page reviews this build against the AI Landing Zone [design checklist](https://azure.github.io/AI-Landing-Zones/architecture/design-checklist/), using its check IDs.

**Summary.** Identity, data access, AI safety, evaluation and cost follow the reference. Governance and monitoring basics (audit policies, resource logs, alerts, tags, a least-privilege deploy identity) are in the Bicep. Network isolation is the main deliberate gap: every service has a public endpoint protected by Entra ID, because the full private pattern costs far more than the build's trial budget. [ADR 0008](adr/0008-network-isolation.md) describes the target and the order to enable it.

Status: **Met**, **Partial**, **Gap (documented)**.

## Compute and cost

| Check | Status | How this build handles it |
| --- | --- | --- |
| C-R1 Compute choice | Met | Container Apps, consumption plan, scale to zero ([ADR 0001](adr/0001-hosting-container-apps.md)). |
| CO-R1 Cost model | Met | [cost.md](cost.md), $20 budget alert, API Management only for demos, teardown script. |
| CO-R2 Provisioned throughput | Met | Pay per token. Provisioned throughput only pays off with steady, measured high volume. |
| CO-R3 Deployment type | Partial | Global Standard, the lowest token price. Records with health information would use Data Zone or regional deployments so processing stays in a known geography. |
| CO-R4 Stop nonproduction | Met | Scale to zero; API Management deleted when not demoing. |

## Data

| Check | Status | How this build handles it |
| --- | --- | --- |
| D-R1 Where state lives | Met | See [Data stores and retention](#data-stores-and-retention). |
| D-R2 Shared resources | Partial | Foundry Agent Service runs in the basic setup: thread state is in Microsoft-managed storage. Production would use the standard setup, where threads, files and vector stores live in the customer's own Cosmos DB, Storage and AI Search, separate from the workload's stores and reachable over private endpoints. |

## Governance

| Check | Status | How this build handles it |
| --- | --- | --- |
| G-R1 Policies | Met | Built-in Azure Policy assignments on the resource group in audit mode (`infra/modules/policy.bicep`). In an enterprise they come from the management group and move to Deny after review. |
| G-R2 Obligations | Met | [security-compliance.md](security-compliance.md) maps HIPAA style controls. |
| G-R3 Responsible AI evaluation | Partial | Extraction recall gates every deploy; deterministic rules check citations and flag determination language on every draft; a person approves every draft. Drafting and QA-judge evals with labeled examples are a next step. |
| G-R4 Content safety | Met | `Microsoft.DefaultV2` content filter (including jailbreak detection) on both deployments. |
| G-R5 Approved models | Met | Audit policy for approved model publishers. |

## Identity and access

| Check | Status | How this build handles it |
| --- | --- | --- |
| I-R1 Service authentication | Met | One user-assigned managed identity for the app with data-plane roles only. Deploy identity is separate: OIDC federation, Reader on the subscription and Contributor on the resource group. |
| I-R2 Privileged human access | Gap (documented) | Tenant-level: MFA for all admins, Privileged Identity Management for Owner and Contributor, a private admin path once endpoints are private. |
| I-R3 Entra instead of keys | Met | Key and local auth disabled on Foundry, Document Intelligence, Search, Cosmos DB and Storage. The AI gateway accepts Entra tokens only. |
| I-R4 Conditional Access | Gap (documented) | Tenant-level (Entra ID P1): require compliant devices and block risky sign-ins for the app registration. |
| I-R5 Least privilege, tested retrieval | Met | `Caseworker` and `Supervisor` app roles; every search is filtered to one case and isolation tests check it ([ADR 0003](adr/0003-retrieval-single-index-case-filter.md), [ADR 0005](adr/0005-identity-managed-identity-app-roles.md)). |
| I-R6 Local auth disabled | Met | From the first deployment. |

## Monitoring

| Check | Status | How this build handles it |
| --- | --- | --- |
| M-R1 Service level objectives | Met | See [Service level objectives](#service-level-objectives). |
| M-R2 Alerts | Met | Web app 5xx and model throttling alerts, plus the budget alert. |
| M-R3 End-to-end tracing | Partial | Foundry sends agent traces to the same App Insights workspace. Adding the Azure Monitor OpenTelemetry distro to the app would put its own requests, searches and model calls in the same trace; prompt content capture should stay off for real case data. |
| M-R4 Resource logs | Met | Diagnostic settings on every data and AI service to Log Analytics. |
| M-R5 Quality drift | Partial | Eval gate on every app deploy; same next step as G-R3. |
| M-R6 Private connectivity diagnosis | Not applicable | No private network yet. |

## Reliability and resource organization

| Check | Status | How this build handles it |
| --- | --- | --- |
| R-R1 Recovery objectives | Gap (documented) | See [Recovery objectives](#recovery-objectives). |
| RO-R1 Regions | Partial | Models in East US 2; AI Search in Central US because Free tier capacity was full. Neither is on the AI Landing Zone list of regions that support a full deployment (East US is). Production would keep all services in one region, chosen for data residency first. |
| RO-R2 Quota | Met | Model quota checked before provisioning: 1,000K tokens per minute Global Standard for each model; Data Zone quota was 0 on the trial subscription. |
| RO-R3 Growth | Gap (documented) | Request quota ahead of onboarding; add a second deployment behind the AI gateway before raising one deployment's capacity. |
| RO-R4 Account and project boundaries | Met | One Foundry account and one project for one workload. |

## Security

| Check | Status | How this build handles it |
| --- | --- | --- |
| S-R1 AI threat protection | Gap (documented) | Defender for Cloud AI threat protection is off to save credits. Production would turn it on for the Foundry account. |
| S-R2 Service baselines | Partial | Key controls are in policy; a full Microsoft cloud security benchmark review is a production step. |
| S-R3 Sensitive data | Gap (documented) | Synthetic data only. Production would classify documents with Microsoft Purview and keep retrieval scoped per case. |
| S-R4 AI attack paths | Met | See [Threat model](#threat-model-owasp-top-10-for-llm-applications). |
| S-R5 Prompt injection | Met | Authorization never depends on model output: the case filter, approval checks and portal write rules are enforced in code ([ADR 0004](adr/0004-deterministic-rules-as-tools.md)). |

## Networking

| Check | Status | How this build handles it |
| --- | --- | --- |
| N-R1 DDoS | Gap (documented) | Platform default protection only. |
| N-R2 Operator access | Gap (documented) | Not needed while endpoints are public. |
| N-R3 Private endpoints | Gap (documented) | [ADR 0008](adr/0008-network-isolation.md). |
| N-R4 Network security groups | Gap (documented) | [ADR 0008](adr/0008-network-isolation.md). |
| N-R5 Web application firewall | Gap (documented) | HTTPS only and Entra sign-in on ingress. Application Gateway WAF in production. |
| N-R6 AI gateway | Partial | Optional API Management with Entra-only access, a per-caller token limit and token metrics. Agent calls go from the Foundry project to its models and do not pass through it. |
| N-R7, N-R9 Egress | Gap (documented) | Unrestricted outbound. Production routes egress through the hub firewall. |
| N-R8 Private DNS | Gap (documented) | [ADR 0008](adr/0008-network-isolation.md). |

## Platform services and infrastructure as code

- **Modules.** The reference uses [Azure Verified Modules](https://aka.ms/AVM). This build uses short hand-written Bicep modules so every line is easy to read; production would move to AVM to inherit Microsoft-maintained defaults.
- **Configuration.** The reference adds App Configuration. Here, settings are azd environment values injected as container environment variables, which is enough for one service.
- **Container Registry.** Basic here; Premium is required for private endpoints.

## Service level objectives

Targets a production deployment would start from, measured in App Insights.

| Objective | Target | Signal |
| --- | --- | --- |
| Availability of the web app | 99.5% of requests succeed per month | Container Apps `Requests` by status code |
| Draft generation latency | 95% of drafts within 90 seconds | App Insights dependency and request duration |
| Draft quality | Extraction recall at least 0.8, zero false fills, on every release | Deploy gate |
| Citation coverage | Every claim in an approved draft has a valid citation | Rule check result in the audit log |
| Index freshness | A newly uploaded document is searchable within 5 minutes | Ingestion audit event to first search hit |

## Data stores and retention

| Store | Holds | Production retention and backup |
| --- | --- | --- |
| Blob Storage | Uploaded case documents | Retain per the agency's records schedule; soft delete and versioning on; delete with the case. |
| AI Search | Chunks and vectors per case | Derived data: rebuilt from Blob Storage, so no backup; delete with the case. |
| Cosmos DB `cases`, `drafts` | Case metadata, AI drafts and human edits | Continuous backup (point in time restore); retain with the case record. |
| Cosmos DB `audit_events` | Append-only audit trail | Continuous backup; retain per audit requirements (often 6 years for health records). |
| Foundry threads | Agent conversation state | Standard agent setup in production so it sits in the customer's Cosmos DB; delete after the draft is stored. |
| Log Analytics | Traces, resource logs | 30 days here; production sets retention per policy and restricts who can query, since traces can contain case details. |

## Recovery objectives

The reference build runs in one region with no zone redundancy, which suits a demo. A production starting point:

- **RTO 4 hours, RPO 15 minutes.** Caseworkers can fall back to the system of record, so a few hours of downtime is tolerable; losing approved drafts is not.
- **Zone redundancy** for the Container Apps environment and Cosmos DB, and Search with at least two replicas.
- **Cosmos DB continuous backup** for point in time restore.
- **Models:** a second deployment in another region behind the AI gateway, so throttling or a regional outage fails over.
- **Second region** only if the RTO tightens: redeploy from Bicep, restore Cosmos DB, rebuild the index from Blob Storage (geo-redundant storage).

## Threat model (OWASP Top 10 for LLM applications)

| Risk | Mitigation in this build |
| --- | --- |
| Prompt injection, direct and through documents | Content filter with jailbreak detection; tools enforce the case filter in code, so injected text cannot widen access. |
| Sensitive information disclosure | Retrieval is scoped to one case; agents never see another case's chunks. |
| Excessive agency | Agents can only search and read; drafts are never final without a supervisor, and the API cannot submit to the system of record. |
| Improper output handling | Templates escape model output; every citation is validated against the case's known chunk IDs. |
| Misinformation | Every claim needs a citation; uncited claims and determination language are flagged by deterministic rules. |
| Unbounded consumption | Per-caller token limit at the AI gateway; scale capped at one replica; budget and throttling alerts. |
| Supply chain | Locked dependencies (`uv.lock`), images built in CI, models from an approved publisher (audit policy). |
