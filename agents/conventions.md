# Conventions

**Purpose:** Binding style and structure rules for code, Terraform, Kubernetes manifests, YAML, and documentation. Linters enforce what they can; this file is authoritative where they can't.
**Canonical for:** naming and style. RFC 2119 keywords (MUST/SHOULD/MAY) apply repo-wide.
**Related:** [repository.md](repository.md) · [stack.md](stack.md)

## General

- UTF-8, LF, trailing newline; enforced via editorconfig + linters.
- Everything version-pinned **in code**: tools in `.mise.toml`, charts in Argo app specs, providers in `versions.tf`, actions by SHA, images by digest. Planning docs state ranges/intent only.
- No TODOs without an issue reference; no commented-out code merged.
- Comments state constraints the code can't express — not narration.

## Go (demo services)

- Layout per service: `cmd/<service>/main.go`, `internal/...`; no shared library between services v1 (copy the ~50 lines of instrumentation glue; a shared module is premature coupling).
- `golangci-lint` with the repo config; table-driven tests; errors wrapped with context.
- Config via env vars only, parsed at startup into a single struct; fault flags live in that struct and are logged (redacted-safe) at boot.
- Distroless static images, non-root.

## Python (AIOps services)

- `uv`-managed projects, `src/` layout; `ruff` (lint+format) and `mypy --strict`; `pytest`.
- Pydantic models generated from / validated against the JSON schemas in `aiops/contracts` — the schema files are the source of truth, code adapts to them.
- No module-level side effects; FastAPI dependency injection for clients (K8s, Prometheus, Loki, Argo, GitHub, LLM) so tests can substitute fakes.
- All external calls: explicit timeouts, bounded retries, structured-logged.

## Terraform

- One module per bounded concern (`network`, `cluster`, `identity`, `storage`, `budgets`); modules contain `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `README.md`.
- No provider blocks in modules; roots own providers/backends. Variables `snake_case`, typed, described; every output described.
- Resource names `aiops-<env>-<component>`; tags via a mandatory `tags` module input merged with the standard set ([finops.md](finops.md)).
- `terraform fmt`, `validate`, `tflint`, Trivy config scan required; `terraform test` for module contracts where meaningful.
- Guardrails as code where possible: instance-type allowlist variable, no NAT resources in the network module.

## Kubernetes / kustomize

- First-party manifests: plain YAML + kustomize, no templating. One logical resource group per file, named `<kind>-<name>.yaml` under the component's `base/`.
- Mandatory labels on everything: `app.kubernetes.io/name|instance|component|part-of|managed-by`.
- Namespaces fixed to the set in [architecture-overview.md](architecture-overview.md); no ad-hoc namespaces.
- Every workload: resources set, liveness+readiness probes, `securityContext` per [security.md](security.md), no `:latest`, image by digest (Kyverno-enforced).
- Overlays may only patch what the parity contract allows ([environments.md](environments.md)).
- Third-party: Helm via Argo CD with per-env values files; chart version bumps are their own PRs.

## YAML

2-space indent, no tabs, no anchors/aliases in gitops trees (kustomize + humans over cleverness), yamllint-clean, quoted strings only when semantically required.

## Alerts & dashboards

- Alert rules: mandatory labels/annotations per [observability.md](observability.md), lint-enforced; `for:` durations explicit; expression comments cite the SLO or symptom they encode.
- Dashboards: JSON in Git, provisioned; UIDs stable; no dashboard exists without an owning component.

## Documentation

- Every `/agents` doc starts with the header block: `# Title`, **Purpose**, **Canonical for**, **Related**. One topic owner per fact: numbers live in exactly one document; others link.
- Markdown: single H1; sentence-case headings; tables for enumerable facts; Mermaid for diagrams (flowchart/sequence/state only — GitHub-renderable); relative links; no hard line-wrapping.
- No dates in doc bodies (Git history is provenance); the only mutable status — and the only dated entries — live in `GUIDE.md` (Status board).
- ADRs: MADR-lite template in `docs/adr/`, numbered `NNNN-slug.md`, immutable once accepted (superseded, never edited).
- Runbooks: one file per runbook id, structure: symptom → impact → diagnosis queries → remediation options → escalation. Written for humans, consumed verbatim by the LLM — keep them literal.

## Naming reference

| Thing | Pattern | Example |
|---|---|---|
| Cluster | `aiops-<env>` | `aiops-dev` |
| AWS resource | `aiops-<env>-<component>` | `aiops-dev-eks` |
| S3 bucket | `aiops-<env>-<purpose>-<account-id>` | `aiops-dev-dossiers-1234...` |
| Secret path | `aiops/<env>/<component>/<key>` | `aiops/dev/orchestrator/anthropic-api-key` |
| Image | `ghcr.io/<owner>/aiops-<service>` | `.../aiops-checkout` |
| K8s ServiceAccount | `<service>` in its namespace | `orchestrator` in `aiops` |
| Metric (custom) | `aiops_*` / `shop_*` | `aiops_incident_duration_seconds` |
| Playbook id | `kebab-case` verb-noun | `restart-workload` |
| Scenario id | `S<n>` | `S5` |
| Runbook id | `rb-<service>-<symptom>` | `rb-payments-hang` |
| Incident id | `inc-<date>-<seq>` | `inc-20260711-003` |
