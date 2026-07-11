# Risks

**Purpose:** Risk register, accepted technical debt, known unknowns with resolution deadlines, and future improvements.
**Canonical for:** risk acceptance status. A risk not listed here is not accepted.
**Related:** [assumptions.md](assumptions.md) · [security.md](security.md) · [finops.md](finops.md)

Likelihood/Impact: L/M/H.

## Register

| Id | Risk | L | I | Mitigation |
|----|------|---|---|-----------|
| R1 | LLM hallucinates cause or action | H | M | Schema + allowlist + bounds + tiers + confidence floor + human approval for state changes + evals gate ([aiops-workflow.md](aiops-workflow.md)) |
| R2 | Prompt injection via telemetry | M | H | Fencing, output constraints, executor independence, injection fixtures block merge ([security.md](security.md)) |
| R3 | Cloud cost runaway (leaked resources, forgotten session) | M | H | Ephemeral-only, budgets+alerts, TTL tags, sweep, no-NAT rule, traps ([finops.md](finops.md)) |
| R4 | LLM spend runaway | M | M | Hard caps in code + provider spend limit + mock-default CI |
| R5 | Remediation loop (agent fights controllers or itself) | M | M | Drift-free T0, HPA exclusion, cooldowns, rate limit, flap suppression, kill switch |
| R6 | Kind e2e flakiness (resource pressure, timing) | H | M | Footprint budget (NFR-P3), convergence gates over sleeps, quarantine policy ([testing-strategy.md](testing-strategy.md)) |
| R7 | Alert noise/storm overwhelms pipeline | M | M | SLO-first alerting, inhibition, correlation, storm cap (3 concurrent incidents) |
| R8 | Secrets leak into dossiers/prompts/repo | M | H | Redaction pass + stats, gitleaks, leak fixtures, no-secret-in-Git design |
| R9 | Spot interruption during demo/e2e | M | L | On-demand flag for `demo`; interruption tolerance is itself a test case |
| R10 | Tool churn invalidates choices (Envoy Gateway cadence, Alloy maturity, EKS versions) | M | M | "Verify at milestone" notes in [stack.md](stack.md); versions pinned in code; ADR on any swap |
| R11 | Anthropic API limits/latency under burst | L | M | Storm cap bounds concurrency; degraded mode = escalate (FR-A5); retry with backoff via SDK |
| R12 | Solo-maintainer bus factor / context loss | H | M | This documentation system + `CLAUDE.md` session protocol; artifacts make incidents replayable |
| R13 | Executor compromise (highest-privilege component) | L | H | Minimal RBAC, namespaced, independent policy, audit, kill switch ([security.md](security.md) threat model) |
| R14 | Parity gap bites at M6 (works on Kind, fails on EKS) | M | M | Parity contract discipline; cloud-only assertions enumerated in advance; first session budgeted as shakeout |
| R15 | Model/pricing changes shift LLM economics | M | L | Costs re-verified at M4/M6 against Models API; `LLMClient` seam makes swaps cheap |
| R16 | GitHub outage blocks Tier-1 remediation | L | L | Degraded-modes table: T0 unaffected, T1 queues then escalates |

## Accepted technical debt

| Item | Rationale | Revisit |
|---|---|---|
| Public subnets, no NAT for ephemeral nodes | ~$35/mo+ saved; compensated ([security.md](security.md)) | If any env becomes persistent |
| Fine-grained PAT instead of GitHub App | App setup overhead vs solo repo | If orchestrator scope grows |
| Manual secret rotation | 4 secrets, solo | M7 hardening review |
| Digest-bump PRs via CI instead of image updater | Fewer moving parts | M8 |
| No K8s events streaming (poll on demand) | Sufficient for dossier windows | If MTTD target missed |
| Orchestrator is a single instance (no HA) | Fail-toward-human design makes downtime an escalation, not an outage | Never (scope) |
| Alertmanager→orchestrator is at-least-once with idempotent intake, no queue | Queue adds infra for marginal gain at this scale | If dedupe bugs appear |

## Unknowns (resolve by)

| Question | Deadline |
|---|---|
| Envoy Gateway on Kind port-mapping ergonomics acceptable? | M2 start |
| VPC CNI netpol behavioral parity with Calico for our policies? | M6 session 1 |
| Actual Sonnet 5 RCA quality at our dossier size (vs needing Opus escalation)? | M4 evals |
| EKS default K8s minor at M6 (pin target)? | M6 start |
| PR-merge approval latency tolerable in demos (or pre-approved demo mode needed)? | M7 rehearsal |
| GitHub Actions Kind job duration within free-tier minutes comfort? | M1 |

## Future improvements (explicitly not committed)

Karpenter, Renovate, Falco runtime security, GitHub App identity, Slack/PagerDuty integration, LLM-judge rubric grading, similar-incident retrieval (embeddings), multi-cluster, Cilium consolidation, OpenTofu migration, devcontainer.
