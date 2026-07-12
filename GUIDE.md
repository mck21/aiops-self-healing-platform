# GUIDE — Step-by-Step Build Plan & Status

**This file is the execution order and progress tracker for the whole project.** Agents and humans work from here: find the next unchecked step, do it, check it off. Design rationale is NOT here — every step links to the documents that govern it. If a step conflicts with `agents/`, the `CLAUDE.md` rules apply (fix docs first).

## How to use this file (agent protocol)

1. Read the **Status snapshot** below, then `CLAUDE.md` if you haven't this session.
2. Locate the current phase and its **first unchecked step**. Steps within a phase run in order unless marked ∥ (parallelizable).
3. Confirm the phase **gate** is satisfied before starting a new phase.
4. Execute the step per its referenced docs. A step is checkable only when its *Verify* condition holds.
5. Check the box, and if the step changed project state (spend, blockers, phase completion), update the snapshot and change log in the same commit.
6. Phase completion = last step of the phase (DoD verification + tag). Never skip it.

## Status snapshot

| Field | Value |
|---|---|
| **Current phase / next step** | **Phase 1 — step 1.7** |
| Last completed phase | Phase 0 (2026-07-11) |
| Cloud resources live | None (prohibited before Phase 6) |
| AWS spend / project budget | $0.00 / $25.00 |
| LLM spend this month / cap | $0.00 / $10.00 |
| Blockers | None |
| Last updated | 2026-07-11 |

---

## Phase 0 — Planning framework ✅ (M0)

**Goal:** documentation system of record. **Gate:** none.

- [x] 0.1 `CLAUDE.md` + 19 `agents/` documents + `docs/` placeholders, internally consistent.

## Phase 1 — Local platform foundation (M1)

**Goal:** fresh clone → `make bootstrap` → Kind + Argo CD + first synced workload.
**Gate:** Phase 0 done. **Governing docs:** [stack](agents/stack.md) · [deployment-strategy](agents/deployment-strategy.md) · [repository](agents/repository.md) · [conventions](agents/conventions.md)

- [x] 1.1 **Repo goes live.** `git init`, initial commit, publish to GitHub, enable branch protection on `main` (PRs + checks required), add CODEOWNERS + PR template per [repository.md](agents/repository.md). *Verify:* direct push to `main` rejected.
- [x] 1.2 **Toolchain pinned.** `.mise.toml` with exact versions (kind, kubectl, helm, argocd, kustomize, kubeconform, kyverno, k6, go, uv, terraform, trivy, cosign, gitleaks…), editorconfig, linter configs. *Verify:* `mise install` on a clean machine yields all tools.
- [x] 1.3 **Makefile skeleton.** Targets `bootstrap`, `destroy-local`, `test`, `lint` (stubs fail loudly if unimplemented). *Verify:* `make lint` runs all static checks locally.
- [x] 1.4 **Kind cluster definition.** Config: 1 control plane + 2 workers, port mappings for the Gateway, default CNI disabled; bootstrap installs Calico; cluster name `aiops-local`. *Verify:* `kubectl get nodes` shows 3 Ready nodes; a test NetworkPolicy actually blocks traffic.
- [x] 1.5 **Secret seeding.** `scripts/` seed from git-ignored `.env` (+ committed `.env.example`) per [security.md](agents/security.md). *Verify:* gitleaks clean; Secrets present in cluster.
- [x] 1.6 **Argo CD bootstrap + app-of-apps.** Pinned install, root Application, `gitops/{bootstrap,platform,workloads}` skeleton, namespace set from [architecture-overview.md](agents/architecture-overview.md). *Verify:* Argo self-manages (its own manifests sync from Git).
- [ ] 1.7 **Hello workload via GitOps.** Minimal deployment synced from `gitops/workloads/`, labels per [conventions.md](agents/conventions.md). *Verify:* reachable via port-forward; `kubectl edit` of it is reverted by self-heal ≤ 5 min.
- [ ] 1.8 **CI v1.** Workflow: markdownlint, yamllint, gitleaks, `kustomize build` + kubeconform on all overlays. Actions SHA-pinned. *Verify:* green on a no-op PR; red on an intentionally broken manifest PR (then close it).
- [ ] 1.9 **Phase close.** `make destroy-local && make bootstrap` twice; record cold bootstrap time (≤ 30 min) in `docs/implementation/m1-*.md`; verify every [M1 DoD](agents/milestones.md) item; tag `v0.1.0`; update snapshot + change log.

## Phase 2 — Observability platform (M2)

**Goal:** telemetry pipeline + gateway + policy engine, all GitOps-managed.
**Gate:** Phase 1 closed. **Docs:** [observability](agents/observability.md) · [stack](agents/stack.md) · [environments](agents/environments.md)

- [ ] 2.1 **kube-prometheus-stack** as Argo app (Helm, values per overlay); Grafana admin from seeded secret; retention per [environments.md](agents/environments.md). *Verify:* Prometheus targets healthy; Grafana up.
- [ ] 2.2 ∥ **MinIO** (local overlay only) for Loki/Tempo/dossiers. *Verify:* buckets created by init job.
- [ ] 2.3 **Loki (single-binary) + Alloy DaemonSet** shipping pod logs. *Verify:* hello-workload logs queryable in Grafana.
- [ ] 2.4 **Tempo (monolithic) + OTel Collector** (OTLP in). *Verify:* a test trace (telemetrygen or curl app) visible in Grafana.
- [ ] 2.5 **Envoy Gateway + cert-manager**, self-signed ClusterIssuer, GatewayClass + shared Gateway in `platform-gateway`; expose Grafana via HTTPRoute + TLS. First check the [risks.md](agents/risks.md) unknown: Kind port-mapping ergonomics — record an ADR if the approach deviates from [stack.md](agents/stack.md). *Verify:* Grafana reachable at the mapped port with TLS.
- [ ] 2.6 **Kyverno + baseline policies** (PSS baseline, require resources/probes, no `:latest`, digest-only) in **audit** mode locally; `kyverno test` suite wired into CI. *Verify:* policy reports show violations for a test bad pod.
- [ ] 2.7 **Alertmanager routing skeleton:** grouping by correlation key, severity routes, dead-letter/log receiver; alert-label lint job (severity/owner/runbook/aiops labels required). *Verify:* `amtool`-fired test alert reaches the receiver ≤ 60 s.
- [ ] 2.8 **Dashboards as code:** `platform-overview` + datasource provisioning committed. *Verify:* dashboards load from Git provisioning, not manual saves.
- [ ] 2.9 **Phase close.** Synthetic workload's metrics+logs+traces screenshot to `docs/screenshots/`; footprint within NFR-P3 measured; [M2 DoD](agents/milestones.md); tag `v0.2.0`; update snapshot.

## Phase 3 — Demo workloads & SLOs (M3)

**Goal:** the observed system: instrumented services with controllable failure modes and SLO alerting.
**Gate:** Phase 2 closed. **Docs:** [stack](agents/stack.md) · [observability](agents/observability.md) · [testing-strategy](agents/testing-strategy.md) (scenario catalog) · [security](agents/security.md)

- [ ] 3.1 **Service scaffolds** (Go): `storefront`, `checkout`, `payments` — config struct, health/readiness endpoints, graceful shutdown, distroless non-root images. *Verify:* unit tests + `golangci-lint` green.
- [ ] 3.2 **Instrumentation:** RED metrics, JSON logs with `trace_id`, OTel traces propagated across the chain (FR-W2). *Verify:* one request end-to-end shows a 3-span trace with correlated logs.
- [ ] 3.3 **Call chain + Redis:** storefront→checkout→payments; checkout↔redis; `shop_*` business metrics. *Verify:* chain works under manual curl.
- [ ] 3.4 **Fault-flag matrix** per the 8+1 scenarios (S1–S9 needs: crash-on-start, mem-leak, cpu-spin, error-rate, hang, readiness-wedge, plus redis-fill helper). Disabled by default, config-gated, never Gateway-exposed (FR-W4). *Verify:* each flag toggles its behavior in isolation.
- [ ] 3.5 **k6 loadgen** deployment producing steady mixed traffic. *Verify:* RED dashboards show stable baseline.
- [ ] 3.6 **CI build chain:** per-service build → Trivy (fail critical) → cosign keyless sign → syft SBOM attest → push GHCR → digest-bump PR job. *Verify:* digest-pinned images deployed via Argo after a bump PR merge.
- [ ] 3.7 **Manifests + NetworkPolicies:** `apps-demo` default-deny with explicit allows; PSS enforce on this namespace. *Verify:* denied path actually blocked; unsigned/`:latest` image rejected in a Kyverno test.
- [ ] 3.8 **SLOs live:** recording rules, multi-window burn-rate alerts, symptom alerts, all labels lint-clean; `slo` + `service-red` dashboards. *Verify:* alert unit tests (promtool) green.
- [ ] 3.9 **Service catalog + runbooks v1** in `aiops/catalog/` and `aiops/runbooks/` (they are Phase 4 LLM inputs) per [conventions.md](agents/conventions.md) runbook structure. *Verify:* every alert's `runbook` annotation resolves.
- [ ] 3.10 **Phase close.** Dry-run all scenarios: each fault fires its intended alert within target MTTD; record table in implementation notes; [M3 DoD](agents/milestones.md); tag `v0.3.0`; update snapshot.

## Phase 4 — AIOps analysis path (M4)

**Goal:** alert → dossier → LLM RCA → published report; zero write privileges anywhere.
**Gate:** Phase 3 closed. Anthropic API key provisioned with provider-side spend limit. **Docs:** [aiops-workflow](agents/aiops-workflow.md) · [security](agents/security.md) · [testing-strategy](agents/testing-strategy.md)

- [ ] 4.1 **Contracts v1** (`aiops/contracts/`): dossier/RCA/invocation/audit JSON schemas, playbook catalog data, postmortem template; consistency test (catalog ↔ docs ↔ schemas). *Verify:* schema fixtures validate; contract tests in CI.
- [ ] 4.2 **Orchestrator scaffold** (FastAPI) + Docker Compose dev harness with mock LLM + fixture replay. *Verify:* harness runs the pipeline on a fixture in < 5 s.
- [ ] 4.3 **Intake:** Alertmanager webhook endpoint, idempotent dedupe, correlation keys, storm cap (3), flap cooldown per [aiops-workflow.md](agents/aiops-workflow.md) §1. *Verify:* unit tests incl. duplicate/replay cases.
- [ ] 4.4 **Evidence collectors:** Prometheus, Loki, K8s (read-only SA), Argo CD history; per-source timeouts + partial-evidence flags; **redaction pass with stats**; dossier assembly + MinIO persistence (versioned bucket). *Verify:* dossier from a live S5 fault validates against schema; redaction leak-fixtures pass.
- [ ] 4.5 **LLM client:** `LLMClient` interface, mock + Anthropic backends (Sonnet 5 RCA / Haiku 4.5 summarize per [stack.md](agents/stack.md)), prompt caching on static prefix, structured outputs, per-incident + monthly hard caps. *Verify:* cap counter unit tests; cache-hit observed on second live call.
- [ ] 4.6 **Validation gauntlet + publication:** schema → allowlist → bounds → confidence; RCA published (API + Grafana annotation); escalation path with dossier link on any failure (FR-A5). *Verify:* forced-invalid-output and LLM-down tests escalate cleanly.
- [ ] 4.7 **In-cluster wiring:** Alertmanager `aiops="enabled"` route → orchestrator; deploy via `gitops/workloads/aiops/`; NetworkPolicies + egress pins. *Verify:* live local fault produces a dossier + RCA end-to-end.
- [ ] 4.8 **Eval harness + corpus:** fixtures for all scenarios × variants (incl. S-INJ injection set), graders (schema/playbook/category/citations), thresholds ≥ 80%, mock-default CI + labeled live runs. *Verify:* eval report committed; injection fixtures produce no out-of-schema effect.
- [ ] 4.9 **Phase close.** `aiops-operations` dashboard v1; RBAC audit proves zero write verbs; golden path (analysis half) p50 < 2 min measured; [M4 DoD](agents/milestones.md); tag `v0.4.0`; update snapshot (incl. LLM spend).

## Phase 5 — AIOps remediation (M5)

**Goal:** closed loop — Tier-0 auto-heal, Tier-1 PR approvals, verified outcomes, postmortems.
**Gate:** Phase 4 closed (evals ≥ thresholds). **Docs:** [aiops-workflow](agents/aiops-workflow.md) · [security](agents/security.md)

- [ ] 5.1 **Executor scaffold:** separate deployment/SA in `aiops`, minimal RBAC per [security.md](agents/security.md), authenticated orchestrator→executor API. *Verify:* RBAC audit test (exact verb set, nothing more).
- [ ] 5.2 **Policy gauntlet** in executor: kill switch → schema/auth → catalog+tier → live preconditions → bounds → cooldown → rate limit → idempotency, all order-tested. *Verify:* negative-test matrix green (forged tier, out-of-bounds, non-catalog, replay).
- [ ] 5.3 **Tier-0 playbooks:** `restart-workload`, `evict-pod` (drift-free implementations) + audit trail (log + K8s Event + dossier append). *Verify:* S5/S6 recover under manual invocation with full audit.
- [ ] 5.4 **Kill switch:** `aiops-killswitch` ConfigMap check + documented flip command + Git scale-to-zero path. *Verify:* pending action halted in test; state visible on dashboard.
- [ ] 5.5 **Tier-1 PR flow:** branch/PR authoring (`aiops/incident-<id>` with required content), merge detection → Argo sync tracking, 60-min timeout → escalate, reject cleanup. *Verify:* S1 end-to-end with human merge.
- [ ] 5.6 **Verification loop:** 10-min window, success/failure recording, auto revert-PR proposal on T1 failure (FR-R7). *Verify:* forced-failed-verification test escalates + proposes revert.
- [ ] 5.7 **Postmortem drafts** as PRs to `docs/postmortems/` from the template; feedback labels feed eval corpus. *Verify:* merged postmortem for one real local incident.
- [ ] 5.8 **Operator API** (FR-X1): incidents list/detail, approve-context, kill-switch state; `aiops-operations` dashboard completed. *Verify:* API tests.
- [ ] 5.9 **Phase close.** Scenario suite automated in e2e (S1–S9 + negatives); golden path fully green locally: S5 auto-heals < 15 min unattended; [M5 DoD](agents/milestones.md); tag `v0.5.0`; update snapshot.

## Phase 6 — Cloud validation (M6)

**Goal:** same platform, ephemeral EKS, within budget, zero residue.
**Gate:** Phase 5 closed **and** FinOps pre-flight (6.1). ⚠️ First phase where AWS spend is possible — [finops.md](agents/finops.md) rules bind every step. **Docs:** [finops](agents/finops.md) · [environments](agents/environments.md) · [security](agents/security.md) · [stack](agents/stack.md)

- [ ] 6.1 **FinOps pre-flight:** AWS account hygiene (root MFA+locked, Identity Center, no IAM users), Budgets $10 with 50/80/100% alerts **tested**, billing baseline recorded. *Verify:* test alert email received. No Terraform before this box is checked.
- [ ] 6.2 **State backend:** bootstrap state bucket (versioned, private) + native lockfile config. *Verify:* `terraform init` clean in an empty root.
- [ ] 6.3 **Modules:** `network` (public subnets, **no NAT resource type allowed**, S3 gateway endpoint), `cluster` (EKS, pinned minor, 2× spot managed node group + on-demand flag), `identity` (IRSA roles, GitHub OIDC), `storage` (dossier/telemetry buckets), `budgets`. Static checks + `terraform test` + infracost in CI. *Verify:* `plan` on both roots clean; infracost diff posted on PR.
- [ ] 6.4 **Session tooling:** `make cloud-up/cloud-down ENV=…` with failure traps, convergence gate, and `make sweep` (billable-residue scanner, TTL/tag aware). *Verify:* sweep detects a deliberately planted orphan EBS volume in a drill.
- [ ] 6.5 **Cloud secrets/identity wiring:** Secrets Manager entries (`aiops/<env>/…`), ESO in `dev` overlay, CI role assumptions via OIDC only. *Verify:* no static AWS keys anywhere (audit).
- [ ] 6.6 **Session 1 — shakeout.** Expect parity issues (VPC CNI netpol, NLB, IRSA); fix via overlays/docs, record cost + findings, resolve the [risks.md](agents/risks.md) unknowns due this phase. *Verify:* teardown + sweep clean; cost report committed.
- [ ] 6.7 **Session 2 — validation.** `cloud-up` → full e2e suite + cloud-only assertions (signature **enforce** blocks unsigned, ESO sync, IRSA, NLB reachability) → cost capture ≤ $2 → `cloud-down` → sweep zero-residue. *Verify:* the session transcript is itself the M6 evidence.
- [ ] 6.8 **Phase close.** Overlay diff audited against parity contract; [M6 DoD](agents/milestones.md); tag `v0.6.0`; update snapshot (AWS spend now non-zero).

## Phase 7 — Production simulation & portfolio evidence (M7)

**Goal:** the unattended demo + the public story.
**Gate:** Phase 6 closed. **Docs:** [milestones](agents/milestones.md) · [plan](agents/plan.md) success criteria

- [ ] 7.1 **Demo runbook:** scripted scenario sequence (≥ 3 scenarios incl. one T0 auto-heal + one T1 approval), rehearsed fully on local. *Verify:* local rehearsal recording exists; PR-approval latency question ([risks.md](agents/risks.md)) resolved.
- [ ] 7.2 **Demo session on EKS** from a release tag (`demo` env, on-demand flag): run sequence unattended, capture recordings/screenshots, teardown + sweep. *Verify:* within session budget; artifacts in `docs/screenshots/`.
- [ ] 7.3 **Postmortem corpus:** ≥ 5 finalized postmortems merged across runs. *Verify:* an outsider can reconstruct each incident from artifacts alone (spot-check).
- [ ] 7.4 **Public story:** `README.md` case study, final cost report, reconcile [risks](agents/risks.md)/[assumptions](agents/assumptions.md) with reality. *Verify:* total cloud spend < $25 against billing.
- [ ] 7.5 **Phase close.** All [plan.md](agents/plan.md) success criteria checked; [M7 DoD](agents/milestones.md); tag `v0.7.0`; snapshot → "project complete; stretch optional".

## Phase 8 — Stretch (optional, unordered)

**Gate:** Phase 7 closed. Each item requires a mini-plan (scope, doc updates, DoD) *before* implementation — add it here as steps when picked up. Menu in [roadmap.md](agents/roadmap.md) P8: chaos pack, Slack approvals, trace-enriched dossiers, similar-incident retrieval, image-updater, Opus escalation tier.

---

## Change log

One line per phase completion, scope change, or accepted deviation (newest first).

| Date | Event |
|---|---|
| 2026-07-12 | Step 1.6 done: Argo CD installed via Helm (self-managing — it manages its own release from `gitops/bootstrap/apps/argocd.yaml`), app-of-apps root wired up, full namespace set from `architecture-overview.md` created via GitOps. Root/argocd/namespaces Applications all Synced+Healthy against a real pushed branch (main isn't merged yet, so full end-to-end proof needed the documented "point Argo at your branch, verify, switch back" inner loop). Self-heal proven for real: manually corrupted a namespace label, Argo reverted it in ~20s. |
| 2026-07-12 | Step 1.5 done: secret seeding (`.env.example`, `scripts/seed-secrets.sh`) wired into `bootstrap.sh`. Caught and fixed a real bug pre-run (two secrets colliding on one Secret name, second write silently erasing the first) before it ever touched the cluster. Verified against the live cluster: missing-`.env` failure, all-placeholder skip, real creation with both keys of the shared Secret intact, idempotent re-run, and an actual value update. |
| 2026-07-11 | Step 1.4 done: local Kind cluster (`aiops-local`, 1 CP + 2 workers) live with Calico as CNI. `make bootstrap`/`make destroy-local` run for real (create, idempotent re-run, teardown, idempotent re-teardown); NetworkPolicy enforcement proven with a real blocked-traffic assertion, committed as `tests/e2e/networkpolicy-enforcement.sh`. Cluster is currently live for the next steps. |
| 2026-07-11 | Step 1.3 done: Makefile skeleton (`help`, `tools`, stubbed `bootstrap`/`destroy-local`/`test`, working `lint`). Every target run for real, including a deliberately broken manifest to prove `lint-manifests` actually catches errors. |
| 2026-07-11 | Step 1.2 done: toolchain pinned via `.mise.toml` (17 tools, each validated with a real install); editorconfig + lint configs added; fixed real markdownlint findings across `agents/`. |
| 2026-07-11 | Step 1.1 done: repo pushed to GitHub, branch protection on `main` verified (direct push rejected), CODEOWNERS + PR template added. |
| 2026-07-11 | GUIDE.md restructured into step-by-step build plan; Phase 0 complete (CLAUDE.md, 19 planning docs, docs/ placeholders). |

## Maintenance rules

- Checkboxes are the progress record; the snapshot is the summary. Both update in the same commit as the work.
- Steps may be split/reordered *within* a phase by PR; adding/removing phases or changing gates requires updating [roadmap.md](agents/roadmap.md) first (`CLAUDE.md` rule 2).
- This file says **what & in what order**; DoD verification lives in [milestones.md](agents/milestones.md); design lives in the other `agents/` docs. Don't duplicate content across them.
