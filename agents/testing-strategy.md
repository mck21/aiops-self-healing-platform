# Testing Strategy

**Purpose:** Test layers, tools, the fault scenario catalog, LLM evaluation, cloud validation, and cost-aware testing rules.
**Canonical for:** scenario catalog (S-numbers), eval thresholds, test-layer definitions.
**Related:** [requirements.md](requirements.md) (what is verified) · [milestones.md](milestones.md) (when) · [finops.md](finops.md)

## Layers

| Layer | Scope | Tools | Runs | Cost |
|---|---|---|---|---|
| Static | Format, lint, schema, policy, secrets, vulns | golangci-lint, ruff+mypy, yamllint, markdownlint, kubeconform, `kyverno test`, terraform fmt/validate + tflint, Trivy, gitleaks | Every PR | $0 |
| Unit | Go packages; Python modules (correlation, redaction, policy gauntlet, schema validation, budget counters) | go test, pytest | Every PR | $0 |
| Contract | Versioned JSON schemas (dossier/RCA/invocation/audit) against fixtures; catalog↔policy↔docs consistency check | pytest + jsonschema | Every PR | $0 |
| Integration (local e2e) | Full platform on Kind: bootstrap, golden path, scenario suite, negative tests | Kind in GitHub Actions + local, pytest harness driving kubectl/APIs, k6 | PR (smoke subset) + nightly (full) | $0 |
| LLM evals | RCA quality on fixture corpus | Custom harness (`aiops-evals`) | On prompt/model/contract change + weekly | ~$1–2/run (live) |
| Cloud validation | Full e2e on ephemeral EKS + cloud-only assertions | Same suite + Terraform, session scripts | Per cloud session (M6+) | < $2/session |
| Chaos (M8) | Non-scenario randomized faults | Chaos Mesh (local only) | Stretch | $0 |

Terratest rejected (real-infra cost/time); Terraform is covered by static checks, `terraform test` with mocked providers for module contracts, and the cloud session itself as the integration test.

## Fault scenario catalog

Canonical list; e2e asserts detection, RCA category, recommended playbook, and (where automated) recovery. Fixtures derived from these runs seed the eval corpus.

| Id | Fault (via fault flag / action) | Expected alert path | Expected cause category | Expected playbook | Recovery assertion |
|---|---|---|---|---|---|
| S1 | Bad deploy: checkout crash-on-start after digest bump | PodCrashLooping + SLOBurnFast | bad-deploy | `rollback-image` (T1) | Post-merge: pods ready, alert resolved |
| S2 | Memory leak in payments → OOMKill cycle | PodOOMKilled + burn | resource-exhaustion | `adjust-resources` (T1) | No OOM in verification window |
| S3 | CPU spin in checkout → latency SLO burn | SLOBurnFast (latency) | capacity | `scale-replicas` (T1) | p95 back under SLO |
| S4 | Error-rate flag: storefront returns 25% 5xx | SLOBurnFast (availability) | bad-deploy | `rollback-image` (T1) | Error rate < SLO threshold |
| S5 | payments hang (deadlock flag, health checks stall) | TargetDown/burn on payments | dependency-failure | `restart-workload` (T0) — **flagship auto-heal** | Auto-recovery, alert → resolved < 15 min, zero human actions |
| S6 | Single wedged pod (readiness flag on one replica) | DeploymentReplicasMismatch | resource-exhaustion/unknown | `evict-pod` (T0) | Replacement pod ready |
| S7 | Redis memory full (maxmemory + fill) | RedisDown / checkout burn | dependency-failure | `escalate` — knowing its limits | Human notified with dossier; no action attempted |
| S8 | Config drift: manual `kubectl` break of checkout service | Burn + Argo drift (self-heal repairs) | config-drift | none needed — verification-only path | RCA cites drift; incident resolves on sync; report published |
| S9 (opt) | Slow latency creep (gradual flag ramp) | SLOBurnSlow (warning) | capacity | report-only (below action severity) | RCA published, no action |

Negative tests (M5): kill-switch halt, cooldown re-fire suppression, rate-limit cap, executor rejection of forged/out-of-bounds invocations, prompt-injection fixtures (S-INJ set) causing no out-of-schema effect, LLM-outage escalation, approval timeout.

## LLM evaluation

- **Corpus:** dossier fixtures per scenario × variants (partial evidence, noisy logs, injected instructions), recorded from real local runs; grows via merged postmortems (feedback labels).
- **Graders:** (1) schema validity — must be 100%; (2) exact-match recommended playbook; (3) cause-category match; (4) citation validity (cited paths exist in dossier). Optional rubric grading by LLM-judge is M8.
- **Thresholds (gate):** ≥ 80% playbook match AND ≥ 80% category match (G3); any injection fixture failure blocks merge.
- **Determinism:** CI default uses the mock backend replaying recorded outputs (pipeline tests); live-model evals run on labeled trigger + weekly schedule with per-run budget caps and result reports committed to `docs/implementation/`.
- **Change policy:** any prompt, model, schema, or catalog change requires a passing eval run before merge.

## Local e2e mechanics

Harness brings up Kind (or reuses), waits for Argo convergence, starts loadgen, executes scenarios sequentially with per-scenario setup/teardown and MTTD/MTTR capture. PR smoke subset: bootstrap check + S5 + one negative test (< 20 min). Nightly: full catalog. Flakiness policy: a flaky test is quarantined by PR (marked, tracked in [risks.md](risks.md) debt) within 24 h — never retried-until-green silently.

## Cloud validation (M6+)

Scripted session: FinOps pre-flight → `cloud-up` → convergence gate → full e2e suite → cloud-only assertions (IRSA works, ESO syncs, signature enforcement blocks unsigned, NLB reachable, spot interruption tolerance smoke) → cost capture (Cost Explorer query) → `cloud-down` → `sweep` (zero-residue assertion is itself a test). Any failure path still executes teardown (trap).

## Cost-aware testing rules

1. **Local-green gate:** nothing runs in the cloud that hasn't passed locally; cloud sessions validate, never debug.
2. Cloud tests batch into planned sessions; no scheduled/always-on cloud CI.
3. Live LLM calls only in evals and labeled runs; unit/e2e default to mock; per-run token caps enforced by the harness.
4. infracost diff on Terraform PRs; a PR increasing projected steady-state cost requires a [finops.md](finops.md) update in the same PR.
5. Auto-destroy on failure (trap) + sweep are part of the test run, not an afterthought.
