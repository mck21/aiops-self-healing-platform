# Project Plan

**Purpose:** Vision, goals, success criteria, and phase overview. This is the top-level "why and what" document; everything else in `/agents` elaborates on it.
**Canonical for:** project goals (G-numbers), success criteria, non-goals at the project level.
**Related:** [requirements.md](requirements.md) · [roadmap.md](roadmap.md) · [milestones.md](milestones.md)

## Vision

Build the internal platform repository of a plausible engineering organization: a Kubernetes platform that runs instrumented microservices, detects incidents from SLO-based alerts, assembles evidence automatically, uses an LLM to produce a structured root cause analysis, and remediates through a policy engine — safe actions automatically, risky actions through GitOps pull requests with human approval.

The repository must demonstrate senior platform engineering judgment, not tutorial output: documented decisions, GitOps-only change management, least-privilege security, reproducible environments, honest cost accounting, and a test suite that proves the self-healing loop end to end.

Two constraints shape every decision:

1. **Local-first.** The entire platform runs on a laptop (Kind + in-cluster services). AWS is used only for short, scripted validation sessions.
2. **Production realism.** Local shortcuts are allowed only where they do not change the architecture (see [assumptions.md](assumptions.md)). The same manifests, dashboards, alerts, and policies deploy to both environments.

## Goals

| ID | Goal | Measure |
|----|------|---------|
| G1 | Reproducibility | Fresh clone → fully working local platform with one documented command, ≤ 30 min cold (≤ 10 min warm cache) |
| G2 | Self-healing | ≥ 8 scripted fault scenarios; Tier-0 scenarios recover without human action, alert → verified recovery < 15 min |
| G3 | RCA quality | ≥ 80% correct root-cause category and recommended playbook on the eval corpus ([testing-strategy.md](testing-strategy.md)) |
| G4 | Analysis latency | Alert received → published RCA report, p50 < 2 min |
| G5 | Cost discipline | Total AWS spend through M7 < $25; idle month < $2; validation session < $2; LLM < $10/month ([finops.md](finops.md)) |
| G6 | Production realism | 100% of cluster state changes via Git (except audited Tier-0 actions); signed images; least-privilege RBAC; SLO-based alerting only |
| G7 | Evidence | Every milestone ends with implementation notes, screenshots/recordings, and (from M4) machine-generated postmortems in `docs/` |

## Success criteria

The project is done when:

- All milestones M0–M7 meet their Definition of Done ([milestones.md](milestones.md)).
- The flagship demo runs unattended: inject fault → alert fires → dossier collected → LLM RCA published → remediation executed (auto or via approved PR) → alert resolves → postmortem drafted — on both Kind and an ephemeral EKS cluster.
- A reviewer can audit any incident after the fact from stored artifacts alone (dossier, RCA, action log, postmortem).
- The AWS account shows no residual billable resources after teardown, verified by script.

## Non-goals

Multi-cluster/multi-region, multi-cloud, real user traffic, multi-tenancy and end-user auth, service mesh, compliance certification, HA guarantees for the observability stack itself, and ML-based anomaly detection (alerting is rule/SLO-based; the LLM does analysis, not detection). Rationale in [assumptions.md](assumptions.md) and [risks.md](risks.md).

## Phases

Detailed sequencing, gates, and deliverables live in [roadmap.md](roadmap.md) and [milestones.md](milestones.md).

| Phase | Theme | Cloud cost |
|-------|-------|------------|
| P0 | Planning & documentation framework (this) | $0 |
| P1 | Local platform foundation: Kind, Argo CD, GitOps skeleton | $0 |
| P2 | Platform add-ons: observability stack, gateway, policy, secrets | $0 |
| P3 | Demo workloads: services, instrumentation, SLOs, fault injection | $0 |
| P4 | AIOps analysis path: detection → dossier → LLM RCA | LLM API only |
| P5 | AIOps remediation: executor, policy tiers, approvals, verification | LLM API only |
| P6 | Cloud validation: Terraform, ephemeral EKS, e2e on AWS | ~$1–2/session |
| P7 | Production simulation & portfolio evidence | ~$2–4 total |
| P8 | Stretch: chaos suite, Slack approvals, trace-enriched dossiers | $0 baseline |

## Operating model

- **Docs-first.** Planning documents are updated before or with the code they govern (see `CLAUDE.md`).
- **Gates.** A phase begins only when the previous milestone's DoD is met; cloud phases additionally require the FinOps pre-flight in [finops.md](finops.md).
- **Decision records.** Planning-level decisions live in [stack.md](stack.md); implementation-time decisions of consequence get an ADR in `docs/adr/`.
- **Solo-maintainer discipline.** One maintainer wearing named ownership hats ([modules.md](modules.md)); PR flow is used regardless, because the remediation design depends on it.
