# Observability

**Purpose:** Instrumentation standards, SLI/SLO definitions, alerting policy, dashboards, and the human incident workflow that the AIOps pipeline plugs into.
**Canonical for:** SLO numbers, alert taxonomy and labels, retention, dashboard inventory.
**Related:** [aiops-workflow.md](aiops-workflow.md) · [stack.md](stack.md) (component choices) · [testing-strategy.md](testing-strategy.md)

## Principles

- **Observability by default:** a service is not "done" without metrics, structured logs, traces, a dashboard, SLOs, and a runbook (FR-W2, DoD gates).
- **Alert on symptoms, page on SLO burn:** users-are-hurting signals page; causes are dashboard/diagnosis material. Every alert is actionable, owned, and runbook-linked; anything else is a recording rule or a dashboard panel.
- **The pipeline is a consumer:** AIOps subscribes to the same alerts humans would receive; it never has private detection logic.

## Signals and collection

| Signal | Production | Collection | Store |
|---|---|---|---|
| Metrics | Prometheus client in services; exporters for K8s/nodes/redis | Prometheus Operator scrape (ServiceMonitors) | Prometheus (local TSDB) |
| Logs | Structured JSON to stdout: `ts`, `level`, `service`, `msg`, `trace_id`, `span_id` + context | Alloy DaemonSet | Loki (object storage) |
| Traces | OTel SDK, W3C tracecontext propagation across the call chain | OTLP → OTel Collector | Tempo (object storage) |
| K8s events / state | API server | Queried on demand by the orchestrator (not streamed v1) | — |
| Deploy history | Argo CD API | Queried on demand by the orchestrator | — |

Instrumentation standards: OTel semantic conventions for spans; RED metrics per service endpoint (`http_server_*` histograms with `service`, `route`, `code` labels); USE via node-exporter/kube-state-metrics; custom domain metrics prefixed `aiops_` (pipeline) or `shop_` (demo business logic). Trace/log correlation via `trace_id` is mandatory — dossiers depend on it.

## SLIs and SLOs (demo services)

SLO window 28 days. Targets are deliberately loose (99%) because chaos scenarios burn budget by design.

| Service | SLI | SLO |
|---|---|---|
| storefront (edge) | Availability: non-5xx / total at the Gateway route | 99.0% |
| storefront | Latency: p95 of successful requests | < 300 ms |
| checkout | Availability (as called by storefront) | 99.0% |
| payments | Availability (as called by checkout) | 99.5% |
| AIOps pipeline (meta) | Alert→RCA published latency p50 | < 2 min (NFR-P1) |

Recording rules compute SLI ratios and burn rates per window. (Sloth considered for rule generation; hand-written rules chosen for transparency at this scale — revisit if SLO count grows.)

## Alerting policy

Multi-window multi-burn-rate on SLOs (SRE workbook standard):

| Alert | Condition (both windows) | Severity |
|---|---|---|
| SLOBurnFast | 14.4× over 5 m and 1 h | critical |
| SLOBurnMedium | 6× over 30 m and 6 h | critical |
| SLOBurnSlow | 3× over 2 h and 1 d | warning |
| SLOBurnTrickle | 1× over 6 h and 3 d | info |

Curated symptom/cause alerts (kept few): `PodCrashLooping`, `PodOOMKilled`, `DeploymentReplicasMismatch`, `TargetDown`, `RedisDown`, `PVCAlmostFull`, `CertExpirySoon`, plus AIOps self-monitoring (`AIOpsPipelineStalled`, `AIOpsLLMBudgetNearCap`).

**Mandatory labels/annotations** (lint-enforced, FR-O4): `severity` (`critical`|`warning`|`info`), `service`, `namespace`, `owner`, `aiops` (`"enabled"`|`"disabled"` — explicit opt-in to the pipeline), annotations `summary`, `runbook` (id resolving to `aiops/runbooks/`).

**Routing (Alertmanager):** group by correlation key (`namespace`, `service`, `alertname` family); `aiops="enabled"` → orchestrator webhook (with retry + dead-letter receiver logged); `critical` additionally → human channel (log receiver v1; Slack is M8); `info` → no notification (dashboard only). Inhibition: cause alerts inhibited while the matching SLO burn alert fires on the same service, so the pipeline receives the symptom with causes available as evidence, not as separate incidents.

## Dashboards (as code)

| Dashboard | Content |
|---|---|
| `platform-overview` | Cluster health, node USE, Argo sync status, capacity |
| `service-red` | Per-service RED, dependency latencies, top routes |
| `slo` | Error budget remaining, burn rates, SLO compliance per service |
| `aiops-operations` | Incidents by state/outcome, pipeline latency, actions by tier/result, verification success rate, LLM tokens + spend vs cap |
| `demo-scenario` | Purpose-built view for recordings: fault timeline vs alert vs remediation vs recovery |

## Retention

Per-environment values in [environments.md](environments.md). Rationale: incidents are analyzed within minutes and dossiers persist the relevant excerpts permanently, so telemetry stores stay small and cheap.

## Incident workflow (human view)

States and automation detail are canonical in [aiops-workflow.md](aiops-workflow.md). Human touchpoints:

1. **Notified** on `critical` (and on any escalation) with a dossier link — not a bare alert.
2. **Approve/reject** Tier-1 remediation PRs; merge is the approval act.
3. **Handle escalations:** Tier-2 recommendations, low-confidence RCAs, failed verifications, LLM outages.
4. **Finalize postmortems:** review/merge the agent's draft PR; feedback labels (`rca_correct`, `playbook_correct`) feed the eval corpus.
5. **Kill switch:** one documented command flips it; state is visible on `aiops-operations`.
