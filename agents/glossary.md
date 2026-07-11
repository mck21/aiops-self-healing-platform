# Glossary

**Purpose:** Canonical terminology. When a term is used in any repository document, it means what this file says. New recurring terms MUST be added here.
**Related:** all `/agents` documents.

| Term | Definition |
|------|------------|
| AIOps | The incident pipeline of this platform: detection → evidence → LLM analysis → recommendation → policy-gated remediation → postmortem. Not ML anomaly detection. |
| Action | A single execution of a playbook against a target. |
| ADR | Architecture Decision Record in `docs/adr/`; captures significant implementation-time decisions. Planning-level decisions live in [stack.md](stack.md). |
| App-of-apps | Argo CD pattern: one root Application that declares all other Applications, enabling one-shot bootstrap. |
| Blast radius | The set of resources an action can affect. Bounded per playbook (namespace, kind, name pattern, numeric limits). |
| Break-glass | Documented manual override procedure bypassing GitOps during an emergency; always followed by a reconciling commit. |
| Burn rate | Speed of error-budget consumption; 1× exhausts the budget exactly at window end. Alerting uses multi-window burn rates. |
| Cloud session | A bounded period (≤ 8 h) in which ephemeral AWS infrastructure exists: create → validate → destroy → sweep. |
| Cooldown | Minimum interval (30 min) before the same playbook may run again against the same target. |
| Correlation key | Deterministic identifier grouping related alerts into one incident (namespace + service + alertname group). |
| Demo suite | The first-party microservices: `storefront`, `checkout`, `payments`, plus `loadgen`. |
| Dossier | The structured evidence bundle for one incident, persisted to object storage before analysis. Schema in [aiops-workflow.md](aiops-workflow.md). |
| Drift | Divergence between Git-declared and live cluster state. Argo CD self-heal reverts it; drift events are evidence. |
| Ephemeral environment | Cloud environment that exists only during a cloud session (`dev`, `demo`). |
| Error budget | 1 − SLO target over the SLO window; the tolerated unreliability. |
| Escalation | Handing an incident to a human with full context when automation cannot or may not proceed. |
| Eval / eval corpus | Recorded dossier fixtures with golden RCA outputs used to regression-test the RCA engine. |
| Evidence window | Time range around an alert from which telemetry is collected (metrics ±30 min, logs ±15 min). |
| Fault flag | Configuration-driven fault injection in a demo service (crash, latency, error rate, leak, hang). |
| Fixture | Recorded input (dossier, alert payload, LLM response) replayed in tests for determinism. |
| GitOps | Operating model where Git is the sole source of desired state and a controller (Argo CD) reconciles the cluster to it. |
| Golden path | The flagship e2e test: fault → alert → dossier → RCA → remediation → verification → postmortem. |
| Golden signals | Latency, traffic, errors, saturation. |
| IaC | Infrastructure as Code (Terraform here). |
| Incident | The stateful record tracking one correlated problem through the AIOps lifecycle. |
| IRSA | IAM Roles for Service Accounts; pod-level AWS identity on EKS. |
| Kill switch | Global control that immediately disables all automated remediation; checked before every action. |
| LGTM stack | Loki (logs), Grafana (visualization), Tempo (traces), Mimir/Prometheus (metrics). |
| Local-first | Design rule: everything develops and runs locally; cloud is for validation only. |
| MTTD / MTTR | Mean time to detect / to recovery. Measured per scenario in e2e tests. |
| Overlay | Kustomize environment layer (`local`, `dev`, `demo`) applied over the shared base. |
| Parity contract | The explicit list of what must be identical across environments and what may differ ([environments.md](environments.md)). |
| Playbook | A versioned, parameterized, allowlisted remediation action definition with tier, preconditions, and bounds. Catalog in [aiops-workflow.md](aiops-workflow.md). |
| Playbook tier | Risk class: **T0** auto-execute, **T1** human-approved via PR, **T2** manual-only. |
| Postmortem | Per-incident retrospective document; agent-drafted, human-finalized, committed to `docs/postmortems/`. |
| PSS | Kubernetes Pod Security Standards (baseline/restricted). |
| RCA | Root cause analysis; here, the schema-valid structured verdict produced by the LLM. |
| RED / USE | Rate-Errors-Duration (services) / Utilization-Saturation-Errors (resources) metric methods. |
| Runbook | Human-readable diagnostic/response guide per alert, in `aiops/runbooks/`; also fed to the LLM as context. |
| Scenario | A scripted fault + expected detection, RCA, playbook, and recovery assertions. Catalog in [testing-strategy.md](testing-strategy.md). |
| Service catalog | Machine-readable per-service metadata (owner, dependencies, SLOs, failure modes, runbooks) in `aiops/catalog/`; LLM context. |
| SLI / SLO | Service level indicator / objective. Definitions in [observability.md](observability.md). |
| Spot | Interruptible discounted EC2 capacity; default for ephemeral nodes. |
| Sweep | Post-teardown script verifying no billable AWS resources remain. |
| Trunk-based | Branching model: short-lived branches merged to protected `main`. |
| Verification window | Post-action period (10 min) in which the triggering alert must resolve for the action to count as successful. |
