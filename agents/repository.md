# Repository

**Purpose:** Directory layout (target state), naming, branching, commit and PR conventions, and directory ownership.
**Canonical for:** repo structure and Git workflow.
**Related:** [conventions.md](conventions.md) · [modules.md](modules.md) (module↔directory mapping)

## Target layout

Directories are created at the milestone that first needs them (see maturity table in [modules.md](modules.md)); only `agents/` and `docs/` exist at M0.

```text
/
├── CLAUDE.md                  # Operating manual for sessions
├── GUIDE.md                   # Step-by-step build plan + status tracking (execution order)
├── README.md                  # Public-facing case study (written M7)
├── Makefile                   # Single human/CI entry point
├── .mise.toml                 # Pinned toolchain
├── agents/                    # Planning system of record (M0)
├── docs/
│   ├── architecture/          # Deep-dive docs produced during implementation
│   ├── adr/                   # Architecture Decision Records
│   ├── implementation/        # Per-milestone notes, cost reports, eval reports
│   ├── screenshots/           # Captured evidence
│   └── postmortems/           # Agent-drafted, human-merged (created M4)
├── infra/
│   └── terraform/
│       ├── modules/           # network | cluster | identity | storage | budgets
│       └── envs/              # dev/ demo/ (roots; backend + variables)
├── gitops/
│   ├── bootstrap/             # Argo CD install + root app (app-of-apps)
│   ├── platform/              # Add-ons: <component>/{base,overlays/{local,dev,demo}}
│   └── workloads/
│       ├── apps-demo/         # Demo suite manifests (same base/overlay shape)
│       └── aiops/             # Orchestrator + executor manifests
├── apps/
│   ├── storefront/ checkout/ payments/   # Go services (cmd/, internal/, Dockerfile)
│   └── loadgen/               # k6 scripts + image
├── aiops/
│   ├── orchestrator/          # Python service
│   ├── executor/              # Python service
│   ├── contracts/             # JSON schemas, playbook catalog, postmortem template
│   ├── catalog/               # services.yaml (service catalog)
│   ├── runbooks/              # <runbook-id>.md per alert
│   ├── evals/                 # fixtures/, golden/, graders, harness
│   └── harness/               # Docker Compose dev loop (mock LLM + fixtures)
├── tests/
│   └── e2e/                   # Scenario suite, golden path, negative tests
├── scripts/                   # bootstrap, cloud-up/down, sweep, readiness gates
└── .github/
    ├── workflows/             # CI (created M1+)
    ├── CODEOWNERS
    └── pull_request_template.md
```

Rules: kustomize trees always `<component>/base` + `<component>/overlays/<env>`; no file lives outside its module's directory; generated artifacts (eval reports, cost captures) go to `docs/implementation/`, never module dirs.

## Naming

- Directories/files: `kebab-case`; Go packages `lowercase`; Python modules `snake_case`.
- Clusters: `aiops-local`, `aiops-dev`, `aiops-demo`. AWS resources: `aiops-<env>-<component>`; globally unique names get an account-id suffix.
- Images: `ghcr.io/<owner>/aiops-<service>` tagged with the git SHA, referenced by digest.
- Full naming table: [conventions.md](conventions.md).

## Branching

Trunk-based. `main` is protected: PRs only, required status checks, linear history, no force-push. Branches are short-lived (< 3 days) and named `<type>/<slug>` with types `feat|fix|docs|chore|refactor|test|exp` — plus `aiops/incident-<id>` reserved for agent-authored remediation branches ([aiops-workflow.md](aiops-workflow.md)). No develop/release branches; releases are tags.

## Commits

Conventional Commits: `<type>(<scope>): <imperative summary>`. Types as above plus `ci`, `build`. Scopes = module names ([modules.md](modules.md)): `infra`, `gitops`, `platform`, `apps`, `aiops`, `contracts`, `evals`, `e2e`, `docs`, `tooling`, `ci`. Body explains *why* when non-obvious. Enforced socially at M0–M2, by commitlint in CI from M3.

## Pull requests

- Small and single-purpose (soft cap ~400 changed lines; docs excluded).
- Template checklist: docs updated same-PR, tests updated, conventions clean, cost impact stated (`none` allowed), milestone reference.
- Required checks per path (defined milestone by milestone); merge = squash.
- Agent-authored PRs follow the same rules plus the extra content requirements in [aiops-workflow.md](aiops-workflow.md); CODEOWNERS routes everything to the maintainer.

## Releases & tags

Annotated tags `v0.<milestone>.<patch>` cut when a milestone's DoD is verified (e.g. `v0.5.0` = M5). `demo` environments deploy only from tags. Tag message links the milestone section and the implementation notes.

## Directory ownership

Ownership hats per directory follow the module table in [modules.md](modules.md); CODEOWNERS encodes it (all routes to the maintainer today, but the structure is real so review routing survives a second contributor).
