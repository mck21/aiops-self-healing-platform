# FinOps

**Purpose:** Budget strategy, cost model, and the preventive/detective/corrective controls that keep this project nearly free.
**Canonical for:** all cost numbers, budgets, and spend rules. Other documents cite this one.
**Related:** [environments.md](environments.md) · [stack.md](stack.md) · [testing-strategy.md](testing-strategy.md)

## Philosophy

Infrastructure is a session, not a state. Anything billable at rest must justify itself in this file. Local-first is the primary cost control; everything else is defense in depth. Free tier is treated as a bonus, never a dependency — all estimates assume standard pricing (AWS free-tier terms changed in 2025 and may not apply to this account).

## Budgets

| Budget | Limit | Enforcement |
|---|---|---|
| AWS monthly | $10 alert budget: notifications at 50/80/100% | AWS Budgets (email) — configured at M6 entry, before any apply |
| AWS project total (through M7) | $25 | Session cost log + monthly review; overrun → stop, re-plan (G5) |
| AWS idle (no sessions) | < $2/month | Steady-state table below; sweep verifies |
| Cloud session | < $2 | Session script records actual vs estimate |
| Anthropic monthly | $10 hard cap in code + provider workspace spend limit | Orchestrator budget counter (FR/guardrails) |
| Anthropic per incident | $0.10 hard cap, ~$0.05 typical | Orchestrator token budget |

## Cost model (estimates, eu-west-1, standard pricing — re-verify at M6)

**Cloud session (hourly):**

| Item | ~$/h |
|---|---|
| EKS control plane | 0.100 |
| 2× t3.medium spot (~0.014 ea; on-demand ~0.046 ea) | 0.028 (spot) / 0.092 (on-demand) |
| NLB | 0.030 |
| EBS gp3 (3× 20 GB pro-rated) | 0.007 |
| S3/requests/misc | ~0.005 |
| **Total** | **~0.17 spot / ~0.23 on-demand** |

→ 4 h validation session ≈ **$0.70–0.95**; 8 h worst case within the $2 target. NAT gateway ($0.045/h + data) is **prohibited** in the network module — nodes use public subnets with locked-down security groups (accepted trade-off, [security.md](security.md)); S3 gateway endpoint (free) included; interface endpoints excluded.

**Steady state (monthly, between sessions):**

| Item | ~$/mo |
|---|---|
| Secrets Manager (~3 secrets × $0.40) | 1.20 |
| S3 (tfstate + dossier archive, few GB) | 0.15 |
| Budgets (2 free), CloudTrail default, GHCR public, GitHub Actions public | 0.00 |
| **Total** | **< $1.50** |

**LLM per incident (Sonnet 5 standard $3/$15 per MTok; intro pricing through 2026-08:**

| Component | Tokens | ~$ |
|---|---|---|
| Static prefix (catalog/schema/rubric, cached) | ~8 k → cache reads ~0.1× | 0.002 |
| Dossier input | ~20 k | 0.060 |
| Verdict output | ~1.5 k | 0.023 |
| Haiku pre-summarization (when logs oversized) | ~30 k in / 1 k out | 0.035 |
| **Typical / worst** | | **~0.06 / ~0.12** |

~100 incidents/month (heavy testing) ≈ $6–9 → under the $10 cap. Mock backend keeps CI at $0.

## Controls

### Preventive

- No cloud code exists before M6; no persistent environments, ever.
- Network module cannot create NAT gateways; instance types constrained by allowlist variable; spot default.
- GHCR over ECR; nip.io over Route53; NLB over ALB; in-cluster MinIO/Redis over managed services.
- Short telemetry retention; dossiers (small) are the durable record.
- infracost diff on every Terraform PR; steady-state increases require editing this file same-PR.
- LLM: prompt caching, Haiku routing, fixture mocks in CI, hard caps in code, provider-side spend limit.

### Detective

- AWS Budgets alerts (50/80/100% of $10); billing console check as part of every session close.
- Per-session cost capture (Cost Explorer) recorded in `docs/implementation/`; monthly one-line spend log.
- `aiops-operations` dashboard tracks LLM tokens/spend against caps.

### Corrective

- `make cloud-down` (terraform destroy) with failure-path trap in every session script.
- `make sweep`: enumerates the account for billable leftovers (EKS, EC2, LB, EBS, EIP, untagged/expired-TTL resources) and fails loudly; run after every session and on budget alerts.
- Kill switch analog for spend: revoking the Anthropic key is a documented one-step action.
- Runaway detected → immediate `cloud-down`+`sweep`, then postmortem before the next session.

## Tagging

All Terraform resources: `project=aiops-self-healing-platform`, `env`, `owner`, `managed-by=terraform`, `ttl` (ISO 8601 expiry). Sweep and humans filter by these; untagged billable resources are treated as leaks.

## Review cadence

Per cloud session (actual vs estimate), monthly (billing + Anthropic console), and at every milestone gate from M6. Estimate drift > 25% → update this file and investigate before the next session.
