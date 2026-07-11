# Requirements

**Purpose:** Functional and non-functional requirements, constraints, acceptance criteria, and explicit scope exclusions. Requirements are testable statements; vision lives in [plan.md](plan.md).
**Canonical for:** FR/NFR identifiers referenced by tests and milestones.
**Related:** [testing-strategy.md](testing-strategy.md) · [milestones.md](milestones.md) · [aiops-workflow.md](aiops-workflow.md)

Keywords MUST/SHOULD/MAY per RFC 2119. Priorities: **M**ust / **S**hould / **C**ould (MoSCoW). Each requirement is verified by the test layer(s) named in Acceptance ([testing-strategy.md](testing-strategy.md)).

## Functional requirements

### Platform (FR-P)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-P1 | The platform MUST run fully on a local Kind cluster with no cloud dependencies (LLM API excepted, mockable). | M | local e2e |
| FR-P2 | All cluster state MUST be declared in Git and reconciled by Argo CD (app-of-apps); manual `kubectl` mutations are prohibited outside break-glass. | M | drift test |
| FR-P3 | One documented command MUST bootstrap the local environment from a fresh clone. | M | bootstrap test |
| FR-P4 | The same manifests (kustomize base) MUST deploy to local and cloud environments, differing only by overlay. | M | overlay diff review + cloud e2e |
| FR-P5 | Cloud infrastructure MUST be fully defined in Terraform and destroyable with one command, leaving no billable residue. | M | teardown sweep |
| FR-P6 | Ingress MUST use the Kubernetes Gateway API. | M | conformance smoke |

### Workloads (FR-W)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-W1 | Demo suite MUST include ≥ 3 microservices with a call chain ≥ 3 deep (storefront → checkout → payments) plus a load generator producing steady traffic. | M | local e2e |
| FR-W2 | Every service MUST expose Prometheus metrics, emit OTLP traces, and log structured JSON with trace correlation. | M | instrumentation test |
| FR-W3 | Every service MUST support deterministic, toggleable fault injection (crash, latency, error rate, memory leak, hang) via configuration. | M | scenario suite |
| FR-W4 | Fault-injection controls MUST be disabled by default and gated so they cannot be triggered anonymously. | M | security review |

### Observability & detection (FR-O)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-O1 | Metrics, logs, and traces MUST be queryable in Grafana from a single pane (Prometheus, Loki, Tempo datasources). | M | manual check + screenshots |
| FR-O2 | Each demo service MUST have defined SLIs and SLOs; alerting MUST be multi-window multi-burn-rate on SLOs plus a curated set of symptom alerts ([observability.md](observability.md)). | M | alert unit tests |
| FR-O3 | Alerts MUST reach the AIOps orchestrator via Alertmanager webhook within 60 s of firing. | M | local e2e |
| FR-O4 | Every alert MUST carry ownership, severity, runbook reference, and AIOps opt-in labels. | M | rule lint |

### Analysis (FR-A)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-A1 | On an AIOps-enabled alert, the orchestrator MUST assemble an evidence dossier (alert, metrics windows, log excerpts, K8s state, deploy history, service catalog entry, runbook) per the schema in [aiops-workflow.md](aiops-workflow.md). | M | dossier schema test |
| FR-A2 | Dossiers MUST be persisted to object storage (MinIO/S3) before analysis and retained for audit. | M | local e2e |
| FR-A3 | The RCA engine MUST return schema-valid structured output: probable cause, confidence, affected components, evidence citations, recommended playbook from the catalog. | M | schema + eval tests |
| FR-A4 | Evidence MUST be treated as untrusted input to the LLM; output MUST be validated against the playbook allowlist before any action ([security.md](security.md)). | M | injection test cases |
| FR-A5 | The pipeline MUST degrade gracefully: if the LLM is unavailable or over budget, the incident escalates to a human with the dossier attached. | M | fault test |
| FR-A6 | Duplicate/flapping alerts MUST correlate into one incident (correlation key + cooldown). | S | scenario suite |

### Remediation (FR-R)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-R1 | Remediation actions MUST come only from the versioned playbook catalog; free-form actions are prohibited. | M | executor policy test |
| FR-R2 | Every playbook MUST have a risk tier: Tier-0 auto-execute, Tier-1 requires human approval via PR merge, Tier-2 manual-only. | M | policy test |
| FR-R3 | Tier-1 remediations MUST be expressed as Git changes (PR opened by the agent; Argo CD applies after merge). | M | local e2e |
| FR-R4 | The executor MUST independently re-validate policy (tier, preconditions, bounds, cooldowns, rate limits, kill switch) regardless of orchestrator input. | M | executor unit tests |
| FR-R5 | A kill switch MUST disable all automated actions immediately and MUST be honored before every action. | M | kill-switch test |
| FR-R6 | Every action MUST be audited: structured log, Kubernetes Event on the target, and appended to the incident dossier. | M | audit test |
| FR-R7 | After action, the orchestrator MUST verify resolution within a bounded window; failure escalates to a human and (for PR-based changes) proposes a revert. | M | scenario suite |
| FR-R8 | Rate limits MUST apply: max 3 automated actions/hour globally, 30-min cooldown per target+playbook. | M | executor unit tests |
| FR-R9 | The agent MUST draft a postmortem per incident and submit it as a PR to `docs/postmortems/`. | S | local e2e |

### Operations UX (FR-X)

| ID | Requirement | Prio | Acceptance |
|----|-------------|------|------------|
| FR-X1 | An operator MUST be able to list incidents, inspect dossiers/RCAs, approve or reject pending actions, and toggle the kill switch via documented API endpoints (UI is out of scope v1). | S | API tests |
| FR-X2 | A Grafana "AIOps operations" dashboard MUST show incident counts, pipeline latency, action outcomes, and LLM spend. | S | manual check |

## Non-functional requirements

| ID | Requirement | Target |
|----|-------------|--------|
| NFR-C1 | Cloud cost | Session < $2; idle month < $2; project total < $25 through M7 ([finops.md](finops.md) is canonical) |
| NFR-C2 | LLM cost | ≤ $0.10 per incident (typical ~$0.05); < $10/month; hard caps enforced in code |
| NFR-P1 | Analysis latency | Alert → published RCA p50 < 2 min, p95 < 5 min |
| NFR-P2 | Recovery latency | Tier-0: alert → verified recovery < 15 min |
| NFR-P3 | Local footprint | Full stack runs in ≤ 12 GB RAM / 6 CPUs on the dev machine |
| NFR-R1 | Agent safety | The AIOps components MUST NOT reduce platform availability: read path is read-only; executor failure mode is "do nothing and escalate" |
| NFR-R2 | Idempotency | Re-delivered alerts/webhooks MUST NOT duplicate incidents or actions (idempotency keys) |
| NFR-S1 | Security | Least-privilege RBAC/IAM, no long-lived cloud keys in CI, signed images, no secrets in Git or dossiers ([security.md](security.md)) |
| NFR-M1 | Maintainability | Conventions enforced by linters in CI; docs updated same-PR (see `CLAUDE.md`) |
| NFR-X1 | Portability | No hard AWS dependency in the platform layer: S3→MinIO, Secrets Manager→bootstrap secrets, EKS→Kind |

## Constraints

- Single maintainer; single AWS account; region `eu-west-1`.
- Public GitHub repository; GitHub Actions for CI; GHCR for images.
- No paid SaaS beyond the Anthropic API and AWS.
- LLM access via Anthropic API with provider-agnostic internal interface ([stack.md](stack.md)).
- Development machine: macOS/Linux with Docker; no Windows support.

## Out of scope

Multi-cluster, multi-cloud, service mesh, real users/tenancy, end-user authn/z, DR/backup beyond Git re-bootstrap, HA observability, compliance regimes, on-call/paging integrations (Slack/PagerDuty are stretch M8), ML anomaly detection, cost optimization of workloads themselves.
