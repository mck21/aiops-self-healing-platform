# Security

**Purpose:** Identity, secrets, least privilege, supply chain, container/K8s hardening, LLM-specific threats, and the threat model.
**Canonical for:** security controls and their required enforcement level per environment.
**Related:** [aiops-workflow.md](aiops-workflow.md) · [stack.md](stack.md) · [environments.md](environments.md)

## Principles

Least privilege everywhere; secure defaults (deny, then allowlist); separation of privilege between analysis and action; no long-lived credentials; everything auditable. Controls are graded per environment only where the parity contract allows (audit vs enforce), never absent.

## Identity & access

| Principal | Mechanism | Scope |
|---|---|---|
| Human (AWS) | IAM Identity Center (SSO), MFA; root user locked with MFA, unused | Admin role for sessions; no IAM users, no static keys |
| Human (cluster) | Identity Center → EKS access entries; local: Kind admin kubeconfig | Session-scoped |
| CI | GitHub OIDC → per-purpose IAM roles (plan-only vs apply; ECR-free by design) | Repo+branch-conditioned trust policies |
| Pods (AWS) | IRSA only: ESO (Secrets Manager read, path-scoped), Loki/Tempo (their buckets), orchestrator (dossier bucket RW) | One role per workload, resource-scoped |
| Orchestrator (cluster) | ServiceAccount, **read-only**: get/list/watch on workloads, pods, events in `apps-demo` + `aiops`; no secret read beyond its own config; Argo CD read token | Verified in M4 DoD |
| Executor (cluster) | ServiceAccount, namespaced to `apps-demo`: patch deployments (restart annotation), delete pods; **explicitly absent:** create/delete workloads, any RBAC/namespace/node/secret verbs, anything cluster-scoped | Verified by RBAC audit test |
| Orchestrator (GitHub) | Fine-grained PAT (v1) limited to contents+PRs on this repo; move to GitHub App if scope grows | Rotated; stored via secrets path below |

## Secrets

- No secret in Git, images, logs, dossiers, or LLM prompts. Enforcement: gitleaks in CI; dossier redaction pass (deny patterns: bearer/API keys, `password=`, emails) with redaction stats recorded per dossier; prompt fixtures include leak tests.
- Cloud: AWS Secrets Manager `aiops/<env>/<component>/<key>` → External Secrets Operator → K8s Secrets. Local: bootstrap-seeded from git-ignored `.env` (`.env.example` committed).
- Secrets in play: Anthropic API key (per-workspace key with a spend limit set at the provider), GitHub PAT, Grafana admin, Redis auth. Rotation manual v1, documented per secret.

## Supply chain

| Control | Requirement |
|---|---|
| Image provenance | CI-only builds; cosign keyless signing (GitHub OIDC identity); Kyverno `verifyImages` — audit in `local`, enforce in `dev`/`demo` |
| SBOM | syft attestation attached per image |
| Vulnerability scanning | Trivy on images (fail critical) and IaC/manifests in CI |
| Pinning | Images by digest; GitHub Actions by commit SHA; Helm charts and tools by exact version (mise); Renovate adoption listed in [risks.md](risks.md) futures |
| Base images | Distroless/static for Go; slim + non-root for Python |

## Container & Kubernetes hardening

- Pod Security Standards **baseline enforced** (Kyverno) in `apps-demo` and `aiops`; restricted profile is the M6 hardening target.
- All first-party pods: non-root, `readOnlyRootFilesystem` where feasible, default seccomp, no privilege escalation, resources always set, probes required (Kyverno-enforced).
- NetworkPolicy default-deny in `apps-demo` and `aiops`; explicit allows for the call chain, telemetry scrape, DNS, and (aiops) egress to K8s API, telemetry APIs, object storage, GitHub, Anthropic. Enforcement engines per [stack.md](stack.md).
- Fault-injection endpoints: disabled by default, enabled per-scenario via config, never exposed through the Gateway, callable only from test tooling identities (FR-W4).

## LLM-specific threats

| Threat | Mitigations |
|---|---|
| Prompt injection via telemetry (attacker-controlled log lines/labels instructing the model) | Evidence fenced as data with explicit "never instructions" framing; output constrained to JSON schema; playbook id + params validated against catalog/bounds; executor re-validates independently of anything the model produced; no free-text ever executed or shelled; injection fixtures in the eval corpus (FR-A4) |
| Data exfiltration through prompts | Redaction before persistence/prompting; dossier size caps; egress NetworkPolicy pins orchestrator's external destinations |
| Model overreach / hallucinated actions | Catalog allowlist, tiers, confidence floor, human approval for state changes, rate limits, kill switch |
| API key abuse / spend attack | Provider-side workspace spend limit + in-code hard caps (per-incident, monthly); key never mounted into demo workloads |
| Remediation loops (agent vs controller/HPA) | Drift-free T0 actions; `scale-replicas` precondition excludes HPA targets; cooldowns; flap suppression treats re-fires as prior-action failures |

## Threat model (summary)

Assets: AWS account/credentials, Anthropic key, GitHub write access, cluster admin, demo endpoints' integrity, dossier store integrity.

| Actor/vector | Path | Controls |
|---|---|---|
| Internet → public demo endpoints | Gateway during cloud sessions | Ephemeral exposure, no real data, fault endpoints unexposed, PSS, NetworkPolicy; accepted residual risk given session lifetime |
| Compromised dependency/action | CI supply chain | SHA-pinned actions, scoped OIDC roles, scans, signing, branch protection |
| Malicious workload content → LLM | Telemetry → dossier → prompt | LLM threat table above |
| Compromised orchestrator | Read-only RBAC; blast radius = evidence disclosure + PR spam | RBAC split, PR review requirement, redaction limiting what evidence contains |
| Compromised executor | Highest-value in-cluster target | Minimal verb set, namespaced, policy engine local to the executor, kill switch, audit trail, rate limits |
| Stolen state bucket access | Terraform state contains topology (no secrets by design) | Bucket private + versioned; no secrets in state (Secrets Manager values created out-of-band) |
| Cost-as-attack (resource stampede) | Compromised CI/credentials creating infra | Budgets + alerts, no NAT/expensive primitives in modules, instance-type allowlist variables, sweep |

Public subnets for ephemeral nodes (no NAT) are an accepted, documented deviation — see [assumptions.md](assumptions.md); compensations: SG default-deny inbound, session lifetime ≤ 8–12 h, no sensitive data.

## Audit & incident response (platform itself)

Executor audit trail (structured log + K8s Events + dossier appends in versioned bucket); Argo CD history; CloudTrail default-on. Break-glass procedure per [deployment-strategy.md](deployment-strategy.md). Suspected compromise runbook: kill switch → revoke Anthropic key + GitHub PAT → `cloud-down`/`sweep` → rotate via Secrets Manager → postmortem. Out of scope: SOC2/ISO compliance, IDS/SIEM, runtime detection (Falco listed as future in [risks.md](risks.md)).
