# Architecture Overview

**Purpose:** System boundaries, major components, interactions, data flow, and control flow. Deliberately implementation-free: no file paths, no code, no resource sizes.
**Canonical for:** component responsibilities and inter-component contracts at the system level.
**Related:** [modules.md](modules.md) · [aiops-workflow.md](aiops-workflow.md) · [deployment-strategy.md](deployment-strategy.md) · [environments.md](environments.md)

## System context

```mermaid
flowchart LR
    eng["Platform engineer"] -->|"pull requests"| gh[("GitHub: repo, PRs, Actions")]
    gh -->|"build, scan, sign"| ghcr[("GHCR image registry")]
    subgraph cluster["Kubernetes cluster (Kind local / EKS cloud)"]
        argo["Argo CD"]
        plat["Platform add-ons"]
        apps["Demo services + loadgen"]
        obs["Observability stack"]
        aiops["AIOps agents"]
        argo --> plat
        argo --> apps
        argo --> aiops
        apps -->|"metrics, logs, traces"| obs
        obs -->|"alerts (webhook)"| aiops
        aiops -->|"tier-0 actions (scoped RBAC)"| apps
    end
    gh -->|"desired state"| argo
    aiops -->|"RCA request / structured verdict"| llm["Anthropic API"]
    aiops -->|"remediation + postmortem PRs"| gh
    aiops <-->|"dossiers, audit trail"| store[("Object storage: MinIO / S3")]
    ghcr -->|"image pulls"| cluster
    tf["Terraform"] -->|"cloud sessions only"| aws["AWS: VPC, EKS, S3, Secrets Manager, Budgets"]
```

## System boundaries

| Boundary | Inside | Outside (integrated via) |
|---|---|---|
| Cluster | Argo CD, platform add-ons, demo services, observability, AIOps agents | GitHub (HTTPS), Anthropic API (HTTPS), object storage (S3 API), registry (pulls) |
| Trust: read path | Orchestrator — read-only cluster + telemetry access | May not mutate workloads; writes only to object storage, GitHub (PRs), and the executor API |
| Trust: write path | Executor — namespaced, verb-limited RBAC | Accepts only catalog playbook invocations; enforces policy independently |
| Trust: untrusted input | Telemetry content (logs, labels, events) entering LLM prompts | Fenced, size-capped, redacted; LLM output constrained to schema + allowlist |
| Cloud | Terraform-managed AWS resources, existing only during sessions | Everything else runs identically without AWS |

## Runtime topology

One namespace layout in every environment:

| Namespace | Components | Notes |
|---|---|---|
| `argocd` | Argo CD | Bootstrap-installed, then self-managed |
| `platform-gateway` | Envoy Gateway, cert-manager | Gateway API entry point |
| `platform-observability` | Prometheus, Alertmanager, Grafana, Loki, Tempo, Alloy, OTel Collector, MinIO (local only) | Alert source and evidence source |
| `platform-policy` | Kyverno + policies | Admission control |
| `platform-secrets` | External Secrets Operator (cloud) | Local: seeded Secrets, no ESO |
| `apps-demo` | storefront, checkout, payments, redis, loadgen | The observed system; default-deny NetworkPolicy |
| `aiops` | orchestrator, executor | Split ServiceAccounts; default-deny NetworkPolicy |

## Data flows

### Telemetry flow

Services expose Prometheus metrics (scraped by the Operator), write structured JSON logs to stdout (collected by Alloy → Loki), and emit OTLP traces (OTel Collector → Tempo). Loki and Tempo persist to object storage. Grafana reads all three. Alertmanager evaluates routes for Prometheus alerts and delivers AIOps-enabled alerts to the orchestrator webhook.

### Incident flow

```mermaid
sequenceDiagram
    participant AM as Alertmanager
    participant O as Orchestrator
    participant T as Telemetry + K8s + Argo APIs
    participant S as Object storage
    participant L as Anthropic API
    participant X as Executor
    participant G as GitHub
    participant H as Human
    AM->>O: alert group webhook (correlation key)
    O->>T: ranged queries: metrics, logs, k8s state, sync history
    T-->>O: evidence
    O->>S: persist dossier (audit)
    O->>L: static context (cached) + fenced dossier
    L-->>O: structured RCA verdict (JSON schema)
    O->>O: validate schema, allowlist, confidence
    alt Tier-0 playbook
        O->>X: invoke playbook (incident-scoped, idempotent)
        X->>X: kill switch, tier, preconditions, bounds, cooldown, rate limit
        X-->>O: action result + audit record
    else Tier-1 playbook
        O->>G: open remediation PR (manifest change + dossier link)
        H->>G: review, merge (or reject / timeout 60 min)
        G-->>O: Argo CD syncs merged change
    else Tier-2 or low confidence or LLM unavailable
        O->>H: escalate with dossier
    end
    O->>O: verification window (10 min): triggering alert must resolve
    O->>S: append outcome to dossier
    O->>G: postmortem draft PR
```

Full lifecycle semantics, schemas, and guardrails: [aiops-workflow.md](aiops-workflow.md).

## Control flows

### Change management (GitOps loop)

All desired state lives in Git. CI validates (lint, tests, policy checks, scans), builds and signs images, and proposes digest bumps. On merge to `main`, Argo CD reconciles every environment tracking `main`. Cloud infrastructure changes flow through Terraform plans reviewed in PRs and applied only during cloud sessions. There are exactly two mutation authorities: Terraform (cloud resources + bootstrap) and Argo CD (cluster state) — plus the executor's audited Tier-0 actions, which are deliberately Argo-compatible (restart annotations, pod eviction) so self-heal does not fight them.

### Remediation authority

The LLM recommends; it never executes. The orchestrator forwards validated recommendations; it holds no write RBAC. The executor is the only component with mutating cluster permissions, re-validates every request against policy it loads from Git-managed config, and refuses anything outside the catalog. Tier-1 changes take the same path as human changes: a PR that Argo CD applies after merge. Kill switch and rate limits sit in the executor, not the orchestrator.

## Environment realization

Identical component set in all environments; differences (cluster substrate, storage backend, secrets source, enforcement modes, retention) are confined to overlays and documented in the parity contract ([environments.md](environments.md)). Cloud sessions add Terraform-managed VPC, EKS, S3 buckets, Secrets Manager entries, and Budgets — nothing else.
