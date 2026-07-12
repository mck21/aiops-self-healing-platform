# Roadmap

**Purpose:** Phase sequencing with objectives and entry/exit gates. Deliverables and Definitions of Done live in [milestones.md](milestones.md) (phase Pn ↔ milestone Mn, one-to-one).
**Canonical for:** ordering and gating between phases.
**Related:** [milestones.md](milestones.md) · [plan.md](plan.md) · [finops.md](finops.md)

```mermaid
flowchart LR
    P0["P0 Planning"] --> P1["P1 Local foundation"] --> P2["P2 Platform add-ons"] --> P3["P3 Workloads + SLOs"] --> P4["P4 AIOps analysis"] --> P5["P5 AIOps remediation"] --> P6["P6 Cloud validation"] --> P7["P7 Production simulation"] -.-> P8["P8 Stretch"]
```

Testing and GitOps are not phases: GitOps is in force from P1, and every phase extends the test suite ([testing-strategy.md](testing-strategy.md)). Infrastructure appears twice deliberately — local infrastructure in P1, cloud infrastructure only in P6, per the local-first rule.

## Phases

### P0 — Planning

Documentation framework (this repository state). **Exit gate:** all `/agents` documents internally consistent; `CLAUDE.md` operational.

### P1 — Local platform foundation

Toolchain pinning (mise), Makefile interface, Kind cluster definition, Argo CD bootstrap, app-of-apps skeleton, first synced hello workload, repo scaffolding per [repository.md](repository.md), initial CI (lint + kubeconform).
**Entry:** P0 gate. **Exit:** M1 DoD; fresh-clone bootstrap proven; drift self-heal demonstrated.

### P2 — Platform add-ons

Observability stack (Prometheus/Alertmanager/Grafana/Loki/Tempo/Alloy/OTel Collector/MinIO), Envoy Gateway + cert-manager, Kyverno + baseline policies, Calico, namespace/NetworkPolicy skeleton. Dashboards and alert rules as code.
**Entry:** M1 DoD. **Exit:** M2 DoD; synthetic telemetry visible end to end; a test alert routes through Alertmanager.

### P3 — Demo workloads and SLOs

storefront/checkout/payments/redis/loadgen built, instrumented, fault-injectable; images signed and digest-pinned from GHCR; SLIs/SLOs defined; burn-rate + symptom alerts live; service catalog and runbooks authored (they are P4 inputs).
**Entry:** M2 DoD. **Exit:** M3 DoD; every fault flag demonstrably fires its intended alert.

### P4 — AIOps analysis path

Contracts (schemas, playbook catalog v1), orchestrator read path: webhook intake, correlation, dossier assembly, persistence, LLM RCA with mock + live backends, RCA report publication, escalation path, eval harness v1 with recorded fixtures. LLM spend caps active from the first live call.
**Entry:** M3 DoD. **Exit:** M4 DoD; eval thresholds met (G3); no write RBAC exists anywhere in AIOps yet.

### P5 — AIOps remediation

Executor with independent policy enforcement, Tier-0 playbooks, Tier-1 PR-based playbooks, kill switch, cooldowns/rate limits, verification loop, postmortem drafts, operator API endpoints. Golden-path e2e green locally.
**Entry:** M4 DoD. **Exit:** M5 DoD; scenario suite passing including negative tests (kill switch, cooldown, injection resistance).

### P6 — Cloud validation

Terraform modules, ephemeral EKS session tooling (`cloud-up`/`cloud-down`/`sweep`), ESO + Secrets Manager, IRSA, GitHub OIDC, Budgets. Full e2e executed on AWS within budget; teardown verified clean.
**Entry:** M5 DoD **and** FinOps pre-flight ([finops.md](finops.md)): budgets configured, spend alerts tested, session script rehearsed with `plan`/dry-run. **Exit:** M6 DoD.

### P7 — Production simulation & evidence

Scripted demo scenarios run on `demo` env; screenshots/recordings captured; postmortems accumulated; README/case-study written; cost report published; risks/assumptions docs reconciled with reality.
**Entry:** M6 DoD. **Exit:** M7 DoD — project success criteria ([plan.md](plan.md)) met.

### P8 — Stretch (optional, unordered)

Chaos Mesh scenario pack (local), Slack approval channel, trace-enriched dossiers (Tempo exemplars), similar-incident retrieval for RCA context, argocd-image-updater evaluation, Opus escalation tier enabled. Each item requires its own mini-plan and doc updates before implementation.

## Cross-phase rules

- A phase MUST NOT start before the previous milestone's DoD is verified.
- Scope changes move through [plan.md](plan.md)/[requirements.md](requirements.md) edits first.
- Any phase discovering a contradiction in `/agents` stops and fixes the document before proceeding (`CLAUDE.md` rule 2).
- Cloud spend is impossible before P6 by construction (no Terraform code exists earlier) — keep it that way.
