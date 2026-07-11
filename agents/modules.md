# Modules

**Purpose:** Decomposition of the repository into owned modules with responsibilities, dependencies, and interfaces.
**Canonical for:** module boundaries and ownership.
**Related:** [repository.md](repository.md) (directory layout) · [architecture-overview.md](architecture-overview.md)

Ownership hats are roles held by the single maintainer; they define which document set governs a module and which "hat" reviews its PRs.

## Module inventory

| Module | Path (planned) | Responsibility | Owner hat | Depends on |
|---|---|---|---|---|
| `docs-planning` | `agents/`, `docs/` | Planning system of record; ADRs; evidence | TPM | — |
| `tooling` | `scripts/`, `Makefile`, mise config | Bootstrap, toolchain pinning, cloud session scripts, sweep | Platform | — |
| `infra-terraform` | `infra/terraform/` | AWS: network, cluster, identity (IRSA/OIDC), storage, secrets, budgets; GitOps bootstrap | Platform | tooling |
| `gitops-config` | `gitops/` | Argo CD app-of-apps, all kustomize bases/overlays | Platform | infra-terraform (cloud) or tooling (local) |
| `platform-addons` | `gitops/platform/` | Gateway API stack, cert-manager, observability stack, Kyverno + policies, ESO, Calico (local) | Platform / Observability / Security | gitops-config |
| `apps-demo` | `apps/`, `gitops/workloads/apps-demo/` | storefront, checkout, payments, redis, loadgen; fault flags; instrumentation | Application | platform-addons |
| `aiops-orchestrator` | `aiops/orchestrator/` | Alert intake, incident state machine, evidence collection, LLM interface, PR authoring, verification, postmortems | AI/SRE | platform-addons, apps-demo (telemetry), aiops-contracts |
| `aiops-executor` | `aiops/executor/` | Playbook execution, independent policy enforcement, kill switch, audit | AI/SRE + Security | aiops-contracts |
| `aiops-contracts` | `aiops/contracts/` | Versioned JSON schemas: dossier, RCA verdict, playbook invocation, audit record; playbook catalog; service catalog; runbooks | AI/SRE | — |
| `aiops-evals` | `aiops/evals/` | Fixture corpus, golden outputs, graders, regression harness for prompts/models | AI | aiops-contracts |
| `tests-e2e` | `tests/e2e/` | Bootstrap test, golden path, scenario suite, drift/kill-switch/teardown assertions | SRE | everything above |
| `ci` | `.github/workflows/` | Lint/test/build/sign/scan pipelines, digest-bump PRs, cloud validation workflow | Platform | modules under test |

## Dependency graph

Arrows read "depends on".

```mermaid
flowchart TD
    ci --> tests_e2e["tests-e2e"]
    tests_e2e --> aiops_orch["aiops-orchestrator"]
    tests_e2e --> aiops_exec["aiops-executor"]
    tests_e2e --> apps["apps-demo"]
    aiops_orch --> contracts["aiops-contracts"]
    aiops_exec --> contracts
    evals["aiops-evals"] --> contracts
    aiops_orch --> addons["platform-addons"]
    apps --> addons
    addons --> gitops["gitops-config"]
    gitops --> infra["infra-terraform"]
    gitops --> tooling
    infra --> tooling
```

Rules: `aiops-contracts` depends on nothing and everything AIOps depends on it — schemas change by versioned, reviewed PR only. No module may import another module's internals; integration happens over the declared interfaces below.

## Interfaces

| Interface | Producer → Consumer | Contract |
|---|---|---|
| Alert webhook | Alertmanager → orchestrator | Alertmanager v4 webhook payload; routing/labels defined in [observability.md](observability.md) |
| Evidence queries | Prometheus/Loki/Tempo/K8s/Argo APIs → orchestrator | Read-only; RBAC and scopes in [security.md](security.md) |
| Dossier | orchestrator → object storage, LLM, evals | `dossier.schema.json` (versioned) — [aiops-workflow.md](aiops-workflow.md) |
| RCA verdict | LLM → orchestrator | `rca.schema.json`; structured output enforced API-side, re-validated client-side |
| Playbook invocation | orchestrator → executor | `invocation.schema.json`; authenticated in-cluster HTTP; executor re-validates policy |
| Audit record | executor → object storage + K8s Events | `audit.schema.json` |
| Remediation/postmortem PRs | orchestrator → GitHub | PR conventions in [repository.md](repository.md); merge = approval |
| Deployable state | gitops-config → Argo CD | kustomize builds must be hermetic and kubeconform-clean |
| Cloud outputs | infra-terraform → tooling/gitops | Terraform outputs (cluster name, OIDC/IRSA ARNs, bucket names) consumed by bootstrap scripts |

## Maturity targets

| Module | Built at | Hardened by |
|---|---|---|
| tooling, gitops-config | M1 | M6 |
| platform-addons | M2 | M6 |
| apps-demo | M3 | M5 |
| aiops-contracts, aiops-orchestrator (read path), aiops-evals | M4 | M7 |
| aiops-executor | M5 | M7 |
| infra-terraform | M6 | M7 |
| tests-e2e | grows M1→M7 | M7 |
