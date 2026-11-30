# 0008. Use public endpoints with Entra auth in the reference build; document the private network target

- Status: accepted
- Date: 2026-11-30

## Context

The Azure AI Landing Zone puts every PaaS service behind a private endpoint, runs the app in a virtual network, sends egress through Azure Firewall, and reaches operators through Bastion and a jumpbox (checks N-R2 to N-R9). This build runs on a trial subscription with about $200 of credits. Approximate list prices per month for the standalone private pattern:

| Component | Approx. USD / month | Why it is needed |
| --- | --- | --- |
| Azure Firewall Standard | ~900 | Egress inspection; usually shared from the platform hub |
| Application Gateway WAF v2 | ~320 | Public ingress with a web application firewall |
| Azure Bastion Standard | ~210 | Operator access to private resources |
| Jumpbox VM | ~70 | Operator tooling inside the network |
| AI Search Basic | ~74 | Free tier does not support private endpoints |
| Container Registry Premium | ~50 | Basic does not support private endpoints |
| Private endpoints (about 8) | ~60 | One per service |
| Private DNS zones (about 8) | ~4 | Name resolution to private IPs |

## Decision

Keep public endpoints, protected by Entra ID on every service and with key auth disabled. Document the private target here, and audit the gap with Azure Policy so it stays visible in the compliance view.

## Target state for production

In an enterprise the workload lands in a subscription that the platform team vends, peered to their hub. The hub already owns the firewall, private DNS zones, Bastion and DDoS protection, so the workload adds only its own pieces:

1. A spoke virtual network with subnets for the Container Apps environment (workload profiles, internal), private endpoints, and Application Gateway, each with a network security group.
2. Private endpoints for Foundry, Document Intelligence, AI Search (Basic or above), Cosmos DB, Storage, Key Vault and Container Registry (Premium), registered in the hub's private DNS zones.
3. Foundry standard agent setup with its own Cosmos DB, Storage and Search, also on private endpoints.
4. API Management in internal mode as the AI gateway, with the agent traffic routed through it as well.
5. Application Gateway WAF v2 as the only public entry point, in front of the internal Container Apps environment.
6. A route table sending egress to the hub firewall, with only the Azure service and package endpoints the app needs allowed.
7. GitHub Actions deploying through self-hosted runners in the network (or Container Apps jobs), since the registry and app are no longer public.

## Order of enablement

DNS must resolve to the private IPs before public access is turned off, or the app loses its dependencies.

1. Spoke network and hub peering; link the hub's private DNS zones.
2. Recreate the Container Apps environment inside the spoke (a network cannot be added to an existing environment).
3. Add private endpoints one service at a time, confirm resolution from the app with `nslookup`, then set `publicNetworkAccess` to `Disabled`.
4. Move ingress behind Application Gateway WAF, then make the Container Apps environment internal.
5. Turn on egress through the firewall last, adding allow rules from the denied traffic logs.
6. Move the network policies from Audit to Deny.

## Alternatives considered

- **Build it behind a `NETWORK_ISOLATION` flag now.** The right shape for production, but a partial version still costs about $200 a month and recreates the Container Apps environment. Not worth it for a reference build.
- **NAT Gateway instead of Azure Firewall.** Gives a fixed outbound IP for about $35 a month but no filtering by name. Fine when only a static IP is needed; the landing zone recommends the firewall for inspection.

## Consequences

- The build stays inside its budget and can be torn down and recreated in minutes.
- Every service is reachable from the internet, though only with an Entra token; key auth is disabled everywhere.
- The audit policies report the public endpoints as non-compliant, which is expected and documents the gap.
