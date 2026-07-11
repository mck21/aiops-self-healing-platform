# Technology Stack

**Purpose:** Every technology decision with rationale, alternatives considered, cost implications, and migration path. Decisions here are binding until amended here (planning-level) or by ADR (implementation-level).
**Canonical for:** technology choices and their justification.
**Related:** [finops.md](finops.md) · [architecture-overview.md](architecture-overview.md) · [environments.md](environments.md)

## Decision drivers (in priority order)

1. **Cost:** free locally; pennies in the cloud; nothing billable at rest.
2. **Parity:** the same artifact must run locally and on AWS.
3. **Production realism:** tools a real platform team would defend in 2026.
4. **Operational simplicity:** solo-maintainable; boring where possible.
5. **Currency:** no tooling with announced end-of-life.

Versions are **not** pinned in this document; they are pinned in code (mise config, Helm chart versions, Terraform constraints) per [conventions.md](conventions.md). "Verify at milestone" notes flag decisions to re-confirm against upstream status when their milestone starts.

## Summary

| Domain | Decision | Rejected alternatives |
|---|---|---|
| Local Kubernetes | Kind | k3d, minikube, Docker Desktop K8s |
| Cloud Kubernetes | EKS (ephemeral, managed node group, spot) | k3s-on-EC2, self-managed kubeadm |
| IaC | Terraform ≥ 1.10, S3 backend + native lockfile | OpenTofu, Pulumi, CDK, CloudFormation |
| GitOps | Argo CD (app-of-apps) | Flux |
| Config management | Kustomize (own workloads); Helm via Argo CD (third-party) | Helm-for-everything, Jsonnet |
| Ingress | Gateway API + Envoy Gateway | ingress-nginx, Traefik, ALB controller |
| CNI / NetworkPolicy | Kind: Calico · EKS: VPC CNI native netpol | Cilium everywhere |
| Metrics | kube-prometheus-stack (Prometheus, Alertmanager, Grafana) | VictoriaMetrics, AMP/AMG |
| Logs | Loki (single-binary) + Grafana Alloy | promtail (EOL), ELK, CloudWatch Logs |
| Traces | Tempo (monolithic) + OpenTelemetry Collector | Jaeger, X-Ray |
| Object storage | MinIO (local) / S3 (cloud) | EBS-backed PVs only |
| Demo services | Go | Python, Node, existing demo apps |
| Load generation | k6 | Locust, vegeta |
| AIOps services | Python 3.12+, FastAPI, official `anthropic` SDK | Go, LangChain |
| LLM | Anthropic API — Sonnet 5 (RCA), Haiku 4.5 (summarization), Opus 4.8 (optional escalation) | self-hosted OSS models as primary |
| Secrets | External Secrets Operator + AWS Secrets Manager (cloud); seeded K8s Secrets (local) | SOPS+age, Vault |
| Policy | Kyverno | OPA Gatekeeper |
| Supply chain | cosign (keyless) + syft SBOM + Trivy | Notary v2 |
| Registry | GHCR (public) | ECR, Docker Hub |
| CI | GitHub Actions | GitLab CI, self-hosted runners |
| Toolchain pinning | mise + Makefile targets | asdf, Nix, devcontainer-only |
| Data store (demo) | Redis (in-cluster, single replica) | RDS, in-cluster Postgres |

## Kubernetes

**Local: Kind.** Conformance-grade upstream Kubernetes via kubeadm; multi-node (1 control plane + 2 workers) matches EKS topology closely enough for scheduling/eviction scenarios; first-class support in CI (GitHub Actions).
*Rejected:* k3d — faster, but k3s deviates from vanilla (bundled Traefik/ServiceLB, SQLite) and reduces EKS parity. minikube/Docker Desktop — single node, weaker CI story.
*Cost:* $0. *Migration:* Kind config is one file; swapping local distro would not touch manifests.

**Cloud: EKS, ephemeral.** EKS is what the demonstrated skill set targets; the control plane is $0.10/h, which is irrelevant for clusters that live hours. Managed node group of 2× spot `t3.medium` (fallback on-demand flag for demo recordings, since spot interruption mid-recording is unacceptable). Kubernetes minor version pinned at M6 to the then-current EKS default (≥ 1.32); Kind pinned to the same minor.
*Rejected:* k3s on a free-tier EC2 instance — cheaper at rest but demonstrates the wrong thing and diverges from the parity contract; the ephemeral model makes EKS affordable. Karpenter/cluster-autoscaler — unnecessary at fixed 2-node scale ([risks.md](risks.md) lists as future).
*Cost:* ~$0.20/h all-in (see [finops.md](finops.md)). *Migration:* node group instance types and count are Terraform variables.

## Infrastructure as Code: Terraform

Terraform ≥ 1.10 with S3 backend and **native S3 lockfile** (`use_lockfile`) — no DynamoDB table to pay for or manage. Module layout in [repository.md](repository.md): `network`, `cluster`, `identity`, `storage`, `budgets`.
*Rejected:* OpenTofu — genuinely open license and drop-in compatible; Terraform chosen for ecosystem recognition. The code stays OpenTofu-compatible (no Terraform-only features beyond 1.10 core), so migration is a binary swap; revisit if licensing posture matters later. Pulumi/CDK — more code surface, less portfolio signal for platform roles. CloudFormation — AWS-only, verbose.
*Cost:* state bucket pennies/month. *Migration:* → OpenTofu trivial; state is standard.

Terraform manages **cloud resources plus the GitOps bootstrap only** (Argo CD Helm release + root Application). Everything inside the cluster beyond that is owned by Git/Argo CD — one reconciliation authority per layer ([deployment-strategy.md](deployment-strategy.md)).

## GitOps: Argo CD

App-of-apps pattern; self-manages after bootstrap; automated sync with self-heal and prune for platform layers. The UI matters for portfolio evidence, and the remediation design leans on the Argo CD API (sync status, history, rollback) as an evidence source.
*Rejected:* Flux — excellent and lighter, but no native UI and smaller demo surface.
*Cost:* $0. *Migration:* manifests are plain kustomize; Flux could adopt the same repo layout.

**Kustomize for first-party workloads** (base + `local`/`dev`/`demo` overlays; images pinned by digest). **Helm charts only for third-party components**, rendered by Argo CD with values files per overlay. This keeps our own YAML diffable and template-free while using upstream charts where maintaining raw manifests would be wasteful.

## Ingress: Gateway API + Envoy Gateway

Gateway API is the current standard; ingress-nginx entered retirement (announced Nov 2025), so a new platform must not adopt it (**verify Envoy Gateway release status at M2**). Envoy Gateway is the CNCF reference implementation with an active release train. Local: Gateway service exposed via Kind `extraPortMappings`/NodePort; cloud: NLB (cheapest managed LB, ~$0.03/h during sessions only).
*Rejected:* ingress-nginx (EOL), Traefik (fine, but Gateway API support secondary), AWS Load Balancer Controller with ALB (breaks parity, adds IAM surface), Cilium Gateway (drags in a CNI decision).
TLS: cert-manager, self-signed ClusterIssuer locally, optional Let's Encrypt HTTP-01 in `demo`. No Route53/external-dns; `nip.io` hostnames against the NLB address ([finops.md](finops.md)).

## NetworkPolicy

Policies are authored once (standard `networking.k8s.io/v1`). Enforcement: **Calico on Kind** (default kindnet does not enforce NetworkPolicy) and **VPC CNI native network policy on EKS**. Accepted parity gap: two enforcement engines, one policy API; e2e asserts enforcement in both.
*Rejected:* Cilium everywhere — strongest tech but heavier operationally on EKS and unnecessary for these requirements.

## Observability

All components run **in-cluster in every environment**, deployed by Argo CD from the same overlays — observability is part of the platform under test, and parity is the point. Docker Compose is used in exactly one place: the standalone AIOps dev harness (agent + fixtures + mock LLM) for fast inner-loop work without a cluster.

- **Metrics/alerting:** kube-prometheus-stack (Prometheus Operator, Alertmanager, Grafana, node-exporter, kube-state-metrics). Short retention (24 h local / 72 h cloud).
- **Logs:** Loki single-binary mode, object-storage backend (MinIO/S3). Collection via **Grafana Alloy** — promtail is deprecated/EOL; do not use it.
- **Traces:** OpenTelemetry SDKs in services → OTel Collector (deployment) → Tempo monolithic mode, object-storage backend. Head sampling locally; small retention.
- **Dashboards/alert rules as code**, provisioned via Git (no click-ops persists).

*Rejected:* Amazon Managed Prometheus/Grafana, CloudWatch — cost at rest, no local story. ELK — operational weight. Jaeger — Tempo integrates with the Grafana/object-storage estate.
*Cost:* $0 local; S3 pennies in cloud sessions.

## Demo workloads

Three first-party **Go** services (`storefront` → `checkout` → `payments`; `checkout` uses Redis) plus a **k6** load generator. First-party because the AIOps loop needs deterministic, parameterized failure modes; existing demos (OpenTelemetry Demo, Online Boutique) are heavy and not fault-controllable enough.
Go: single static binary, tiny distroless images, mainstream platform language, trivial instrumentation via otel-go + promclient.
*Rejected:* polyglot demo suite — more realism, more maintenance; rejected for scope ([assumptions.md](assumptions.md)).
Redis in-cluster, single replica, no persistence guarantees — it exists to create realistic dependency and failure surface, not to be a database. *Rejected:* RDS (cost, session lifetime), CloudNativePG (scope).

## AIOps services

**Python 3.12+ / FastAPI** for `orchestrator` and `executor`: the LLM/SDK ecosystem, JSON-schema tooling, and eval tooling are strongest in Python; these services are I/O-bound control-plane components where Go's advantages don't pay.
**Direct `anthropic` SDK behind a thin internal `LLMClient` interface.** *Rejected:* LangChain/framework layers — unnecessary abstraction over ~3 call sites; harder to audit token spend and prompts.

### LLM selection

| Role | Model | Why |
|---|---|---|
| RCA analysis (default) | `claude-sonnet-5` | Strong reasoning at $3/$15 per MTok (intro $2/$10 through 2026-08-31); fits the ≤$0.10/incident budget |
| Evidence compression | `claude-haiku-4-5` | $1/$5 per MTok; summarizes oversized log windows before RCA |
| Escalation (optional, config-gated) | `claude-opus-4-8` | For incidents flagged low-confidence twice; disabled by default for cost |

Techniques: prompt caching on the static context prefix (service catalog, playbook menu, output schema — cache reads ~0.1×), structured outputs (`output_config.format` JSON schema) so the RCA verdict is machine-parseable by construction, strict token budgets per incident with hard-stop counters. Local/CI default is a **fixture-based mock LLM**; live calls only in labeled runs and evals. Pricing/model IDs re-verified against the Models API at M4.
*Rejected as primary:* self-hosted OSS model (Ollama) — quality/latency trade for RCA not worth it; kept as an optional offline dev backend behind `LLMClient`.
*Migration:* `LLMClient` is the seam; swapping providers touches one module.

## Secrets

- **Cloud:** External Secrets Operator syncing from AWS Secrets Manager (IRSA-scoped). Naming: `aiops/<env>/<component>/<key>`.
- **Local:** bootstrap script seeds K8s Secrets from a git-ignored `.env` file. Documented as dev-only; same Secret names as ESO produces, so workloads are identical.
- **CI:** GitHub OIDC federation to per-purpose IAM roles; no long-lived keys.

*Rejected:* SOPS+age — solid, but nothing secret needs to live in Git in this design, and one runtime mechanism (ESO) is simpler than two. Vault — operational weight far beyond scope.
*Cost:* Secrets Manager $0.40/secret/month × ~3 (see [finops.md](finops.md)).

## Policy & supply chain

- **Kyverno:** Pod Security Standards baseline (enforce in workload namespaces), require resource requests/limits and probes, forbid `:latest`, verify image signatures (enforce in cloud/demo, audit locally). YAML-native policies test cleanly with `kyverno test` in CI.
  *Rejected:* Gatekeeper/Rego — more power, more language surface; not needed.
- **cosign keyless** signing in CI (GitHub OIDC identity), **syft** SBOM attestation, **Trivy** image + IaC scanning (fail on critical).

## Registry & CI

**GHCR public images** — free forever, works identically for Kind and EKS pulls, no ECR/IAM plumbing. Digest-pinned references in overlays; a CI job proposes digest-bump PRs (poor-man's image updater; argocd-image-updater rejected for v1 as extra moving part).
**GitHub Actions**: free for public repos; jobs defined at their governing milestones (no pipelines exist at M0).

## Developer toolchain

**mise** pins every CLI (kind, kubectl, helm, argocd, terraform, go, python/uv, k6, kyverno, cosign, trivy…) via one committed config; **Makefile** is the human/CI interface (`make bootstrap`, `make test-e2e`, `make cloud-up`, `make cloud-down`, `make sweep`). *Rejected:* Nix (learning-curve cost), devcontainer-only (slower inner loop; may be added later as an option).
