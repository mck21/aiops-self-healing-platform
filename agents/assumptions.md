# Assumptions & Simplifications

**Purpose:** Explicit assumptions the design depends on, intentional simplifications with their production counterparts, and designed-in extension points.
**Canonical for:** what is deliberately not production-grade and why that's acceptable.
**Related:** [risks.md](risks.md) · [requirements.md](requirements.md) (constraints)

## Assumptions

| Id | Assumption | If it breaks |
|----|-----------|--------------|
| A1 | Single maintainer with senior review discipline (self-review via PR checklists) | Add CODEOWNERS reviewers; process already PR-shaped |
| A2 | Public repo; nothing in it is confidential; images public on GHCR | Would require ECR + auth redesign ([stack.md](stack.md) migration notes) |
| A3 | Dedicated AWS account, region `eu-west-1`, standard pricing (free tier not assumed) | Region is a variable; multi-account is out of scope |
| A4 | Traffic is synthetic (k6); no real users, no PII anywhere | PII would trigger a data-handling redesign (out of scope) |
| A5 | Dev machine: 16 GB+ RAM, Docker, macOS/Linux | NFR-P3 footprint budget protects this |
| A6 | Anthropic API remains available with structured outputs + caching at ~current pricing | `LLMClient` seam; degraded mode is escalation |
| A7 | GitHub (repo/Actions/GHCR) is the collaboration substrate | Deep coupling accepted; documented in R16 |
| A8 | Tool ecosystem (Argo, Envoy GW, Alloy, Kind) stays on current trajectories | R10 + verify-at-milestone notes |

## Intentional simplifications

Each row: what we do vs what production would do. These are conscious scope decisions, not oversights; changing one requires editing this file and usually [plan.md](plan.md) non-goals.

| Area | Here | Production counterpart |
|---|---|---|
| Cloud network | Public subnets, SG-restricted, no NAT | Private subnets, NAT/endpoints, inspection |
| Environments | Ephemeral dev/demo; no staging→prod chain | Persistent prod, progressive delivery |
| HA | Single replicas for observability + AIOps; fail-toward-human | HA pairs, PDBs, multi-AZ guarantees |
| Data layer | In-cluster single Redis, disposable | Managed store, backups, DR |
| DNS/TLS | nip.io + self-signed/LE-optional | Real domains, ACM/LE automation |
| Human alerting | Log receiver + dashboard (Slack = M8) | Paging service, on-call rotation |
| Approval identity | Repo maintainer merge = approval | RBAC'd approval system, separation of duties |
| Secret rotation | Manual, documented | Automated rotation |
| Multi-tenancy | None; namespaces separate concerns, not tenants | Tenant isolation model |
| Compliance | None claimed | Controls mapping, evidence automation |
| Anomaly detection | Rule/SLO alerts only; LLM analyzes, never detects | Possibly ML detectors feeding the same pipeline |

## Extension points (design must keep these cheap)

- **LLM provider/model:** everything behind `LLMClient`; prompts and schemas are provider-neutral data.
- **Playbooks:** catalog is data + per-playbook executor handlers; adding one is additive (see change bundle in [aiops-workflow.md](aiops-workflow.md)).
- **Evidence sources:** dossier assembly is a pipeline of typed collectors; new sources (Tempo traces, cost data) add a collector + schema field group.
- **Detection sources:** intake is webhook-shaped; a second source (e.g. K8s events stream) would normalize into the same incident model.
- **Approval channels:** approval is an interface with one implementation (PR merge); Slack (M8) adds an implementation, not a redesign.
- **Environments:** adding `staging` = new overlay + row in [environments.md](environments.md); nothing structural.
- **Clusters:** app-of-apps per cluster; multi-cluster would parameterize the root app (explicitly out of scope, but not blocked).
