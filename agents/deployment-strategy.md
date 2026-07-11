# Deployment Strategy

**Purpose:** How changes move from a laptop to running environments: development loops, GitOps workflow, promotion, and rollback.
**Canonical for:** change-management and release mechanics.
**Related:** [environments.md](environments.md) · [repository.md](repository.md) · [architecture-overview.md](architecture-overview.md)

## Principles

1. **Local-first:** every change is proven on Kind before any cloud session consumes it.
2. **Git is the only door:** two mutation authorities exist — Terraform (cloud resources + bootstrap) and Argo CD (cluster state). Humans and the AIOps agent both change the cluster by changing Git.
3. **Immutable artifacts:** images referenced by digest; promotion moves references, never rebuilds.
4. **Rollback = revert:** the undo of any change is a Git revert (or Terraform apply of the previous revision), not an imperative fix.

## Flow

```mermaid
flowchart LR
    dev["feature branch"] -->|"PR: CI lint, unit, kubeconform, kyverno test, scans"| main["main (protected)"]
    ci["CI on merge: build → sign → SBOM → push GHCR"] -->|"digest-bump PR"| main
    main -->|"Argo CD auto-sync"| local["local (Kind)"]
    main -->|"cloud session"| devenv["dev (ephemeral EKS)"]
    main -->|"tag vX.Y.Z"| tag["release tag"] -->|"cloud session"| demo["demo (ephemeral EKS)"]
```

## Inner loop (developer)

- **Services (Go/Python):** unit tests locally; `make deploy-local SERVICE=x` builds, `kind load`s, and points the service's Argo Application at the feature branch for iteration. Before PR: reset to `main` tracking.
- **Manifests/platform:** edit overlay/base, `kustomize build | kubeconform` locally, push branch, point local Argo app at branch, observe. Cloud environments never track branches.
- **AIOps agents:** Docker Compose harness (agent + fixtures + mock LLM) for sub-second iteration without a cluster; Kind for integration.

## Outer loop (merge → environments)

1. PR to `main` with required checks (see [repository.md](repository.md)); docs updated same-PR.
2. Merge triggers image build where sources changed: build → Trivy scan → cosign keyless sign → syft SBOM attest → push GHCR → CI opens a digest-bump PR against the overlays. Manifests-only changes skip straight to sync.
3. Local cluster auto-syncs `main` (self-heal + prune on platform apps).
4. `dev` consumes `main` at whatever commit the cloud session bootstraps; a session runs the full e2e suite as its purpose.
5. `demo` consumes only annotated release tags cut after a green `dev` session.

## Bootstrap sequences

**Local:** `make bootstrap` → mise ensures tools → Kind cluster from config → Calico → seed Secrets from `.env` → install Argo CD (pinned manifest) → apply root app → Argo converges everything → readiness gate script confirms health.

**Cloud:** `make cloud-up ENV=dev` → FinOps pre-flight (budget alert active, tag vars set) → `terraform apply` (VPC without NAT, EKS, IRSA, S3, Secrets Manager, Budgets) → Terraform installs Argo CD + root app pointing at the env overlay → converge → e2e → `make cloud-down` (`terraform destroy`) → `make sweep`.

Terraform's in-cluster footprint ends at the root Application deliberately: one reconciler per layer, no TF/Argo tug-of-war.

## Rollback

| Layer | Mechanism |
|---|---|
| Workload/platform manifests | `git revert` → auto-sync. Emergency: Argo CD rollback to previous sync, immediately followed by the matching revert commit (cluster must never stay ahead of Git). |
| Images | Digest pin revert (same PR mechanics); previous digests retained in GHCR. |
| AIOps Tier-1 actions | They *are* PRs → same revert path. Failed verification auto-proposes the revert PR (FR-R7). |
| AIOps Tier-0 actions | Restart/evict are self-limiting; the "rollback" is escalation. |
| Cloud infra | `terraform apply` of previous revision; worst case `cloud-down`/`cloud-up` — environments are ephemeral by design. |
| Break-glass | Documented manual procedure: disable self-heal on the affected app, act, then reconcile Git and re-enable within the same session. Every break-glass use gets a postmortem. |

## Drift policy

Self-heal ON for platform and workload apps in all environments. Manual cluster mutation outside break-glass is prohibited; drift events are surfaced (Argo notifications → logs) and count as incident evidence. Executor Tier-0 actions are chosen to be drift-free (restart annotation, pod deletion) so self-heal never fights remediation.

## DB migrations

Not applicable v1 (Redis, no schema). If a schema-bearing store is ever added, migration jobs run as Argo pre-sync hooks — decision recorded here first.
