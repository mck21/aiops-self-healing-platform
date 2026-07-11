# Environments

**Purpose:** Environment matrix, parity contract, lifecycle rules, and configuration strategy.
**Canonical for:** what environments exist, how long they live, and what may differ between them.
**Related:** [deployment-strategy.md](deployment-strategy.md) · [finops.md](finops.md) · [stack.md](stack.md)

## Matrix

| | `local` | `dev` | `demo` |
|---|---|---|---|
| Purpose | Daily development; all functional testing | Cloud integration validation | Production simulation, recordings, portfolio evidence |
| Substrate | Kind (1 CP + 2 workers) on dev machine | EKS, 2× spot t3.medium | EKS, 2× t3.medium (on-demand flag allowed) |
| Lifecycle | Persistent (cheap to recreate) | **Ephemeral, ≤ 8 h**, destroyed same day | **Ephemeral, ≤ 12 h**, destroyed same day |
| Git revision tracked | `main` (feature branches allowed for iteration) | `main` | Release tag |
| Object storage | MinIO in-cluster | S3 | S3 |
| Secrets source | Bootstrap-seeded K8s Secrets from git-ignored `.env` | ESO ← Secrets Manager | ESO ← Secrets Manager |
| LLM backend | Mock (fixtures) by default; live opt-in | Live, capped | Live, capped |
| Ingress exposure | localhost port mapping, self-signed TLS | NLB + nip.io, self-signed TLS | NLB + nip.io, optional Let's Encrypt |
| Kyverno signature verify | Audit | Enforce | Enforce |
| Telemetry retention | Metrics 24 h, logs 3 d, traces 24 h | 72 h / 3 d / 72 h | 72 h / 3 d / 72 h |
| Cost target | $0 | < $2/session | < $2/session |
| Access | Developer | IAM Identity Center role, session-scoped | Same |

No persistent cloud environment exists. The only always-on AWS resources are the Terraform state bucket, the Secrets Manager entries, and Budgets (< $2/month — [finops.md](finops.md)).

## Parity contract

**MUST be identical across environments** (single kustomize base; drift here is a bug):

- Component set and namespace layout
- All first-party manifests (modulo the allowed differences below)
- Third-party chart versions and values structure
- Dashboards, recording rules, alert rules, Alertmanager routing logic
- Kyverno policy definitions (mode may differ), NetworkPolicies
- AIOps contracts, playbook catalog, policy tiers, prompts
- Container image digests

**MAY differ per overlay** (exhaustive list; adding an item requires editing this file):

- Replica counts, resource requests/limits, HPA bounds
- Storage class and PVC sizes; object-storage endpoint (MinIO vs S3)
- Secrets backend wiring (seeded vs ESO)
- Gateway exposure (port mapping vs NLB) and TLS issuer
- Kyverno verify mode (audit vs enforce), telemetry retention
- LLM backend selection and spend caps
- CNI/enforcement engine (Calico vs VPC CNI) — policy definitions identical
- Loadgen intensity; fault-injection enablement (never enabled by default anywhere)

## Configuration strategy

One kustomize base per component; one overlay directory per environment (`local`, `dev`, `demo`). Overlays contain only patches within the MAY-differ list plus environment identity (cluster name `aiops-local|aiops-dev|aiops-demo`, labels, endpoints). Argo CD ApplicationSets/values select the overlay by environment. No templating in first-party manifests; anything conditional beyond kustomize patches indicates a design problem.

## Lifecycle rules

- `dev`/`demo` exist only inside a **cloud session**: `make cloud-up ENV=dev` → validate → `make cloud-down ENV=dev` → `make sweep`. The up-script schedules nothing; the human (or CI job) that created the session destroys it — enforced by session checklist and Budget alerts as backstop ([finops.md](finops.md)).
- All cloud resources carry tags: `project`, `env`, `owner`, `ttl` (ISO timestamp). The sweep script flags anything tagged past TTL or untagged.
- `local` may be destroyed/recreated freely; it holds no state of record (Git and GHCR do).
- Promotion path and rollback: [deployment-strategy.md](deployment-strategy.md).
