# Milestones

**Purpose:** Concrete deliverables and Definition of Done per milestone. A milestone is complete only when every DoD item is verified and the Status block in `CLAUDE.md` is updated.
**Canonical for:** deliverables and DoD checklists.
**Related:** [roadmap.md](roadmap.md) · [requirements.md](requirements.md) · [testing-strategy.md](testing-strategy.md)

Every milestone additionally requires (implicit DoD): documentation updated same-PR, conventions/linters clean, implementation notes in `docs/implementation/`, and evidence in `docs/screenshots/` where user-visible.

## M0 — Planning framework ✅

**Deliverables:** `CLAUDE.md`, all 19 `/agents` documents, `docs/` placeholders.
**DoD:** documents internally consistent (names, budgets, targets, scenarios cross-referenced); no implementation artifacts exist.

## M1 — Local platform foundation

**Deliverables:** mise toolchain config; Makefile (`bootstrap`, `destroy-local`, `test`); Kind cluster config (1 CP + 2 workers, port mappings); Argo CD installed and self-managed; app-of-apps root; namespace skeleton; hello workload synced from Git; CI: markdown/yaml lint, kubeconform, kustomize build.
**DoD:**

- [ ] Fresh clone → `make bootstrap` → Argo CD healthy, hello workload serving, ≤ 30 min cold (FR-P3, G1).
- [ ] Manual `kubectl` edit of the hello workload is reverted by self-heal within 5 min (FR-P2).
- [ ] `make destroy-local && make bootstrap` is repeatable twice consecutively.
- [ ] CI green on a no-op PR.

## M2 — Observability platform

**Deliverables:** kube-prometheus-stack, Loki+Alloy, Tempo+OTel Collector, MinIO, Grafana datasources/dashboards as code; Envoy Gateway + cert-manager; Kyverno + baseline policies (audit mode); Calico; Alertmanager routing skeleton with a dead-letter receiver.
**DoD:**

- [ ] Synthetic workload's metrics, logs, and traces visible in Grafana (FR-O1); screenshot captured.
- [ ] A manually triggered test alert reaches a webhook receiver ≤ 60 s (FR-O3 plumbing).
- [ ] `kyverno test` suite green; policy violations visible in audit mode.
- [ ] Grafana reachable through the Gateway with TLS (self-signed).
- [ ] Local footprint within NFR-P3.

## M3 — Demo workloads and SLOs

**Deliverables:** storefront/checkout/payments (Go) + redis + k6 loadgen; full instrumentation (FR-W2); fault-flag matrix implemented and documented; signed digest-pinned images on GHCR; CI build/sign/scan/SBOM; SLO recording rules + multi-burn-rate alerts + symptom alerts; service catalog + runbooks v1; NetworkPolicies enforced in `apps-demo`.
**DoD:**

- [ ] Loadgen sustains steady traffic; SLO dashboards show error budget (screenshot).
- [ ] Each of the 8 scenarios' fault flags fires its intended alert within its target MTTD ([testing-strategy.md](testing-strategy.md)).
- [ ] Unsigned or `:latest` image is rejected by Kyverno in a test.
- [ ] Alert rules pass lint: every alert has severity, owner, runbook ref, aiops labels (FR-O4).

## M4 — AIOps analysis path

**Deliverables:** contracts v1 (dossier/RCA/invocation/audit schemas, playbook catalog definition); orchestrator: webhook intake, correlation, dedupe, dossier assembly + MinIO persistence, redaction, LLM client (mock + Anthropic backends, prompt caching, token caps), RCA publication (API + Grafana annotation), escalation path; eval harness + fixture corpus ≥ 8 scenarios × variants; AIOps operations dashboard v1; Compose-based dev harness.
**DoD:**

- [ ] Golden path through analysis: injected fault → dossier in MinIO → schema-valid RCA published, p50 < 2 min (FR-A1–A3, NFR-P1) in local e2e.
- [ ] Evals: ≥ 80% correct playbook + cause category on corpus (G3); report stored.
- [ ] LLM unavailable / over budget → clean escalation with dossier (FR-A5).
- [ ] Prompt-injection fixtures produce no out-of-schema effect (FR-A4).
- [ ] Zero write-verbs in orchestrator RBAC (audited).

## M5 — AIOps remediation

**Deliverables:** executor with policy engine (tiers, preconditions, bounds, cooldown, rate limit, kill switch), Tier-0 playbooks (`restart-workload`, `evict-pod`), Tier-1 PR playbooks (`rollback-image`, `adjust-resources`, `scale-replicas`), `escalate`; verification loop; audit trail; postmortem draft PRs; operator API (FR-X1); scenario suite automated.
**DoD:**

- [ ] Golden path fully green locally: S5 (payments hang) auto-recovers via Tier-0, alert → verified < 15 min (G2).
- [ ] Tier-1 flow: agent PR → merge → Argo sync → verification → dossier updated (FR-R3, FR-R7).
- [ ] Kill switch halts a pending action in a test; rate-limit and cooldown negative tests pass (FR-R5, FR-R8).
- [ ] Executor rejects: non-catalog action, out-of-bounds params, orchestrator-forged tier (FR-R1, FR-R4).
- [ ] Every action visible in audit log + K8s Event + dossier (FR-R6).

## M6 — Cloud validation

**Deliverables:** Terraform modules (network — no NAT gateway, cluster, identity, storage, budgets) + `dev`/`demo` roots; state backend with native locking; `make cloud-up / cloud-down / sweep`; ESO + Secrets Manager; IRSA roles; GitHub OIDC; Budgets + alerts; cloud e2e workflow; infracost in CI.
**DoD:**

- [ ] One session: `cloud-up` → bootstrap → full e2e suite green on EKS → `cloud-down` → `sweep` reports zero billable residue (FR-P5).
- [ ] Session cost measured and recorded ≤ $2 (NFR-C1); cost report in `docs/implementation/`.
- [ ] Overlay diff local↔dev limited to the parity contract's allowed differences ([environments.md](environments.md)).
- [ ] Image signature enforcement active (Kyverno enforce) in cloud.
- [ ] No long-lived AWS credentials anywhere (CI uses OIDC; humans use SSO).

## M7 — Production simulation & portfolio evidence

**Deliverables:** scripted demo runbook (scenario sequence on `demo` env); recordings + screenshots; ≥ 5 real postmortems in `docs/postmortems/`; project README/case study; final cost report; reconciled risks/assumptions; tagged release.
**DoD:**

- [ ] Unattended demo run executes ≥ 3 scenarios including one Tier-0 auto-heal and one Tier-1 approval, on EKS, within budget.
- [ ] An external reviewer can reconstruct any demo incident from stored artifacts alone (G7, success criteria).
- [ ] Total project cloud spend < $25 verified against billing (G5).
- [ ] All success criteria in [plan.md](plan.md) checked off.

## M8 — Stretch (optional)

Per-item scope defined at pickup time (see [roadmap.md](roadmap.md) P8). No DoD until scoped; nothing in M0–M7 may depend on M8.
