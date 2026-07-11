# CLAUDE.md — Repository Operating Manual

This repository is an **AI-Powered Self-Healing Kubernetes Platform**: a production-grade AIOps platform that deploys microservices to Kubernetes, observes them, detects incidents, performs LLM-assisted root cause analysis, and executes policy-gated remediation — built local-first with AWS used only for ephemeral validation.

## Source of truth

**`/agents` is the planning system of record.** Every architectural, technological, procedural, and cost decision lives there. Code, manifests, and pipelines implement those documents; they never override them.

Rules, in priority order:

1. **Consult before implementing.** Before writing any code, read the `/agents` documents relevant to the task (see doc map below). Never implement from memory of a previous session.
2. **No contradiction.** If an implementation need conflicts with a planning document, stop. Update the planning document first (with reasoning, via the same PR), or record an ADR in `docs/adr/` for significant implementation-time decisions. Then implement.
3. **Docs move with code.** Any change that alters architecture, interfaces, conventions, cost profile, or scope updates the affected `/agents` documents in the same PR. A PR that makes documentation false is an incomplete PR.
4. **Stay within the active milestone.** Implement only what the current milestone in `agents/milestones.md` calls for. Do not scaffold ahead.
5. **Cost gate.** Never create AWS resources unless the active milestone explicitly requires them, and always plan the teardown before the apply. Local (Kind/Docker) is the default execution environment. See `agents/finops.md`.
6. **Conventions are binding.** Naming, structure, and style follow `agents/conventions.md` and `agents/repository.md`.

## Session protocol

1. Read this file.
2. Read `GUIDE.md` — the step-by-step build plan and status tracker. It tells you the current phase and the next unchecked step; follow its agent protocol.
3. Read the task-relevant documents from the map below (each GUIDE step also links its governing docs).
4. Work. Verify against the step's *Verify* condition, acceptance criteria in `agents/requirements.md`, and the milestone DoD in `agents/milestones.md`.
5. Check off completed steps and update the GUIDE status snapshot in the same commit; update touched documentation.

## Doc map

| Task involves | Read first |
|---|---|
| Scope, goals, success criteria | `agents/plan.md`, `agents/requirements.md` |
| Choosing/using a technology | `agents/stack.md` |
| System structure, data/control flow | `agents/architecture-overview.md`, `agents/modules.md` |
| Sequencing and deliverables | `agents/roadmap.md`, `agents/milestones.md` |
| Terraform / AWS resources | `agents/stack.md`, `agents/environments.md`, `agents/finops.md`, `agents/security.md` |
| Kubernetes manifests / GitOps | `agents/deployment-strategy.md`, `agents/environments.md`, `agents/conventions.md` |
| Metrics, logs, traces, alerts, SLOs | `agents/observability.md` |
| Incident pipeline, LLM, remediation | `agents/aiops-workflow.md`, `agents/security.md` |
| Tests of any kind | `agents/testing-strategy.md` |
| Secrets, IAM, RBAC, supply chain | `agents/security.md` |
| Spending money | `agents/finops.md` (always) |
| Repo layout, branches, commits | `agents/repository.md`, `agents/conventions.md` |
| Ambiguous terms | `agents/glossary.md` |
| Accepting a risk or shortcut | `agents/risks.md`, `agents/assumptions.md` |

## Directory contract

- `agents/` — planning documents (this system of record).
- `docs/architecture/` — deep-dive architecture docs produced during implementation.
- `docs/adr/` — Architecture Decision Records (implementation-time decisions).
- `docs/implementation/` — per-milestone implementation notes.
- `docs/screenshots/` — captured evidence per milestone.
- Implementation directories (`infra/`, `gitops/`, `apps/`, `aiops/`, `tests/`, `scripts/`) are created only when their milestone begins. Layout is specified in `agents/repository.md`.

## Status & next steps

Both live in **`GUIDE.md`**: the status snapshot (phase, spend, blockers) and the ordered step checklist. Never decide "what's next" from memory — the first unchecked step in the current phase is next, and it may only be started if its phase gate is satisfied.

Fixed invariants: cloud resources may not exist before Phase 6; the active milestone's DoD in `agents/milestones.md` defines what "done" means.
