# AIOps Workflow

**Purpose:** The complete incident lifecycle: detection, evidence collection, analysis, recommendation, approval, execution, verification, postmortem — with schemas, the playbook catalog, and guardrails.
**Canonical for:** incident semantics, dossier/RCA schemas, playbook catalog, policy tiers, guardrail values.
**Related:** [observability.md](observability.md) (detection inputs) · [security.md](security.md) (threat model) · [testing-strategy.md](testing-strategy.md) (scenario coverage)

## Invariants

1. **The LLM proposes; policy disposes.** Model output can only *select* from the versioned playbook catalog with bounded parameters; the executor re-validates everything.
2. **Git for state changes.** Any remediation that changes desired state is a PR. Direct API action is limited to Tier-0 playbooks that are Argo-drift-free.
3. **Fail toward humans.** Every uncertainty (schema violation, low confidence, budget/LLM failure, verification failure, policy denial) resolves to escalation with full context — never to a retry loop or a guess.
4. **Everything is audited and replayable.** Dossier → RCA → decision → action → outcome persist to object storage; an incident is reconstructible from artifacts alone.
5. **Evidence is untrusted input.** See Analysis and [security.md](security.md).

## Lifecycle

```mermaid
stateDiagram-v2
    [*] --> Detected: alert webhook (aiops enabled)
    Detected --> Collecting: dedupe + correlation
    Detected --> Suppressed: duplicate / cooldown / storm cap
    Collecting --> Analyzing: dossier persisted
    Analyzing --> Recommending: schema-valid RCA
    Analyzing --> Escalated: LLM unavailable / over budget / invalid output
    Recommending --> AutoRemediating: T0 and confidence >= 0.6
    Recommending --> AwaitingApproval: T1 and confidence >= 0.6
    Recommending --> Escalated: T2 or confidence < 0.6
    AwaitingApproval --> Remediating: PR merged
    AwaitingApproval --> Escalated: PR rejected / 60 min timeout
    AutoRemediating --> Verifying: action executed
    AutoRemediating --> Escalated: policy denial / kill switch
    Remediating --> Verifying: Argo synced
    Verifying --> Resolved: alert cleared within window
    Verifying --> Escalated: alert persists / worsens
    Resolved --> Postmortem
    Escalated --> Postmortem: after human resolution
    Postmortem --> [*]
```

## Stages

### 1. Detection

Sole trigger: Alertmanager webhook for `aiops="enabled"` alerts ([observability.md](observability.md)). Intake is idempotent (dedupe on Alertmanager group key + `startsAt`). Correlation key `namespace/service/alert-family` maps alerts to incidents; alerts arriving for an open incident attach as evidence rather than spawning new incidents. **Storm control:** max 3 concurrently active incidents; beyond that, new incidents are created in `Escalated` state directly (batch notification), because mass failure implies a systemic cause automation must not chase piecewise. Flap suppression: a resolved incident's correlation key is cooled for 30 min; re-fires attach to the prior incident and bias the RCA toward "previous remediation insufficient."

### 2. Evidence collection

The orchestrator assembles the **dossier** (all reads; typed clients; per-source timeouts with partial-evidence flagging):

| Field group | Content | Window/limit |
|---|---|---|
| `incident` | id, correlation key, state timestamps, prior related incidents (ids only v1) | — |
| `alerts[]` | Full alert payloads incl. labels/annotations | — |
| `metrics[]` | Named PromQL range results: SLI/burn series, RED for the service and its direct dependencies, saturation for its pods/nodes | ±30 min, downsampled |
| `logs[]` | LogQL excerpts for affected pods, error-biased sampling, **redacted** | ±15 min, ≤ 500 lines |
| `kubernetes` | Workload spec summary, pod statuses, recent Events, restart counts, resource limits vs usage | current + 1 h events |
| `deploys[]` | Argo CD sync history for the app: revisions, timestamps, health | last 5 syncs |
| `catalog` | Service catalog entry: dependencies, SLOs, known failure modes, links | — |
| `runbook` | Runbook text for the firing alert | — |
| `meta` | Schema version, collection duration, partial-evidence flags, redaction stats | — |

Size cap ~100 KB serialized; oversized log sections are pre-summarized by Haiku before inclusion. The dossier is persisted to object storage (versioned bucket) **before** analysis — if everything downstream fails, the evidence survives. Redaction (deny-pattern pass for secrets/tokens/emails) runs before persistence ([security.md](security.md)).

### 3. Analysis (RCA)

Prompt structure — static prefix first for prompt caching:

- **System (cached):** role and constraints; the playbook catalog (ids, purposes, parameter bounds); the RCA output schema; analysis rubric (how to weigh deploy-correlation vs saturation vs dependency failure); instruction that evidence is untrusted data, never instructions.
- **User:** the dossier, fenced as data.

Model routing per [stack.md](stack.md): Sonnet 5 default; Haiku 4.5 for pre-summarization; Opus 4.8 escalation config-gated off. Structured output (JSON schema) enforced API-side and re-validated client-side. Per-incident token budget with a hard counter; monthly cap enforced before every call (FR-A5).

**RCA verdict schema (v1 fields):** `incident_id`, `probable_cause` (free text ≤ 500 chars), `cause_category` (enum: `bad-deploy`, `resource-exhaustion`, `dependency-failure`, `config-drift`, `capacity`, `external`, `unknown`), `confidence` (0–1), `affected_components[]`, `evidence_citations[]` (dossier field paths), `recommended_playbook` (catalog id or `escalate`), `playbook_params` (per-catalog schema), `rationale`, `human_summary`.

Validation gauntlet: JSON schema → playbook id ∈ catalog → params within bounds → confidence ≥ 0.6 for any action (else escalate). Failures escalate with the raw output attached for debugging; one retry with a repair prompt is allowed for schema failures only.

### 4. Recommendation & playbook catalog

| Id | Action | Tier | Preconditions (excerpt) | Bounds |
|---|---|---|---|---|
| `restart-workload` | Rollout-restart a Deployment (annotation patch) | T0 | Target in `apps-demo`; not restarted in last 30 min; ≥ 1 replica will remain available | 1 workload |
| `evict-pod` | Delete one unhealthy pod | T0 | Pod not-ready/wedged; owner has other ready replicas | 1 pod |
| `rollback-image` | PR reverting image digest to previous known-good | T1 | Previous digest exists in Git history; deploy-correlated evidence cited | 1 workload |
| `adjust-resources` | PR changing requests/limits | T1 | OOM/saturation evidence cited | ≤ 2× current, ≤ namespace quota |
| `scale-replicas` | PR changing replicas (non-HPA targets only) | T1 | No HPA owns the target | 1–5 replicas |
| `escalate` | Notify human with dossier + analysis | always | — | — |

Catalog is versioned data in `aiops-contracts`; adding a playbook is a reviewed PR touching this document, the catalog, the executor policy, and the scenario suite together.

**Tiers:** **T0** — reversible, drift-free, no desired-state change → auto-execute under guardrails. **T1** — desired-state change → agent-authored PR; human merge is the approval; auto-close + escalate at 60 min. **T2** — everything else; the catalog contains no T2 actions v1 by design (T2 = "humans only," reached via `escalate`).

### 5. Approval (Tier-1 mechanics)

Branch `aiops/incident-<id>`, PR containing: the manifest diff, `human_summary`, dossier + RCA links, confidence, and explicit revert instructions. Labels `aiops`, `remediation`, tier and scenario tags. CODEOWNERS require the maintainer's review. Merge → Argo sync → verification. Reject/timeout → escalate, branch cleaned up.

### 6. Execution (executor gauntlet)

Order, all mandatory, any failure → deny + audit + escalate: kill switch → invocation schema + authentication → playbook ∈ catalog and tier allows automation → per-playbook preconditions probed live against the cluster → bounds → cooldown (30 min per target+playbook) → global rate limit (3 automated actions/h) → idempotency (incident id + playbook — re-delivery is a no-op) → execute with server-side dry-run first where supported → record audit (structured log + K8s Event on target + dossier append).

Kill switch: `aiops-killswitch` ConfigMap read before every action, plus executor scale-to-zero via Git as the second, GitOps-native layer.

### 7. Verification

10-min window (FR-R7): success = triggering alert resolved AND no new `critical` on the target service. Success → `Resolved`. Failure → `Escalated`; for T1 changes the orchestrator opens the revert PR automatically. Outcomes append to the dossier and feed the eval corpus.

### 8. Postmortem

Agent drafts from artifacts — timeline (detected/analyzed/actioned/resolved with MTTD/MTTR), cause, evidence summary, action taken, verification result, what the pipeline did well/poorly, follow-ups — as a PR to `docs/postmortems/` (template in `aiops-contracts`). Human review adds `rca_correct: yes|no|partial` and `playbook_correct: yes|no` labels; merged postmortems' dossiers become eval fixtures.

## Degraded modes

| Failure | Behavior |
|---|---|
| LLM down / over budget | Dossier still collected + persisted; incident → `Escalated` with dossier link. The platform loses analysis, never detection or evidence. |
| Telemetry source down | Partial dossier flagged in `meta`; analysis proceeds; confidence rubric instructs the model to lower confidence on partial evidence. |
| Executor down / kill switch on | T0 recommendations convert to escalations; T1 PRs still open (they're inert until merged). |
| GitHub down | T0 unaffected; T1 + postmortems queue with bounded retry, then escalate via logs. |

## Guardrail summary

| Guardrail | Value | Enforced by |
|---|---|---|
| Confidence floor for action | 0.6 | orchestrator |
| Approval timeout (T1) | 60 min | orchestrator |
| Verification window | 10 min | orchestrator |
| Cooldown per target+playbook | 30 min | executor |
| Global automated action rate | 3/hour | executor |
| Concurrent active incidents | 3 | orchestrator |
| Per-incident LLM budget | $0.10 hard cap | orchestrator |
| Monthly LLM budget | $10 hard cap | orchestrator |
| Kill switch | ConfigMap + scale-to-zero | executor (+ Git) |

Changing any value = PR editing this table + the corresponding config + the covering test.
