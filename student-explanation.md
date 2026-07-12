# Student Explanation — What We're Doing and Why

This file explains every step of [`GUIDE.md`](GUIDE.md) in plain language, like I'd explain it to a junior engineer. `GUIDE.md` is the source of truth for *order and status*; this file is the source of truth for *"wait, why are we doing this?"*.

**This file is updated every time a step is completed or the plan changes** — re-read the relevant section if you're jumping back in.

**Progress:** Phase 1, step 1.7 is next. Steps 1.1–1.6 are done (marked ✅ below).

## Quick glossary (things you'll see a lot)

- **Kubernetes (K8s):** a system that runs and manages containers (packaged apps) across multiple machines, restarting them if they crash and routing traffic to them.
- **GitOps:** instead of manually running commands against the cluster, you commit the desired state to Git, and a robot (Argo CD) makes the cluster match it automatically.
- **CNI:** the plugin that handles networking between containers in Kubernetes.
- **Kustomize / Helm:** two ways to write and reuse Kubernetes YAML config without copy-pasting everything per environment.
- **SLO:** a promise about reliability, like "99% of requests succeed." Alerts fire when we're at risk of breaking it.
- **LLM / RCA:** LLM = the AI model (Claude). RCA = Root Cause Analysis — the AI's diagnosis of *why* something broke.
- **Playbook:** a pre-approved, scripted fix (e.g. "restart the service") the AI is allowed to choose from — it can never invent its own action.

---

## Phase 0 — Planning

**0.1 — Write the planning docs.** ✅ Before writing any code, we wrote ~20 documents describing what we're building, which technologies we'd use and why, how much it can cost, and how to test it. Like an architect's blueprints before construction starts: it's much cheaper to fix a bad idea on paper than after it's built.

## Phase 1 — Local platform foundation

**Goal of this phase:** get a real (but completely free) Kubernetes cluster running on your laptop, managed entirely through Git.

**1.1 — Repo goes live.** ✅ We created the GitHub repo and turned on branch protection, so nobody — not even us — can push straight to `main`. Every change has to go through a Pull Request. We also added a PR template and a `CODEOWNERS` file. This is the same discipline a real engineering team uses, and it forces good habits from day one.

**1.2 — Pin the toolchain.** ✅ We use a tool called `mise` to install *exact* versions of every command-line tool the project needs (Kubernetes tools, Terraform, linters, etc.). This means the project behaves identically on any machine — no "works on my computer" bugs. We didn't just guess version numbers: we actually installed everything and ran it before committing, and deliberately stayed on the older, more proven version of a few tools (Helm, cosign, k6) whose newest release just shipped and hasn't been tested with the rest of our stack yet.

**1.3 — Makefile skeleton.** ✅ A `Makefile` is a menu of short commands (`make lint`, `make bootstrap`, ...) so you don't have to remember long, complicated ones. We wired up `make lint` for real — it checks our Markdown, YAML, and scans for accidentally-committed secrets — and left `make bootstrap`/`make test` as clear "not built yet" placeholders that fail loudly instead of pretending to work.

**1.4 — Kind cluster + Calico.** ✅ "Kind" (Kubernetes IN Docker) spins up a *real*, working 3-node Kubernetes cluster using Docker containers pretending to be servers — completely free, on your laptop. Kubernetes needs a CNI (networking plugin); we chose Calico instead of Kind's built-in one because Calico can actually *enforce* NetworkPolicy rules (firewall rules between pods), which matters a lot for security later — Kind's default CNI silently ignores those rules. We proved it works: created two test pods, confirmed they could talk to each other, blocked them with a policy, and confirmed the block actually took effect.

**1.5 — Secret seeding.** ✅ Apps need secrets (passwords, API keys), but secrets must never be committed to Git. We added a script that reads secrets from a private file on your machine (`.env`, which Git is told to ignore) and loads them into the cluster as Kubernetes Secrets — one per app that needs one. Values you haven't filled in yet are safely skipped instead of breaking the script. While testing this for real, we caught a bug where two secrets sharing one name would have overwritten each other — fixed it before it ever touched the cluster.

**1.6 — Argo CD bootstrap + app-of-apps.** ✅ Argo CD is the tool that makes this project "GitOps": instead of us running `kubectl apply` by hand, Argo CD continuously watches our Git repo and automatically updates the cluster to match it. The "app-of-apps" pattern means one root config points to every other app, so one command can boot the *entire* platform. We even made Argo CD manage *itself* the same way — a neat trick where it treats its own installation as just another thing to keep in sync with Git. We proved self-healing for real: manually broke a setting Argo CD manages, and watched it get automatically fixed back within about 20 seconds. Along the way we hit a very "real infrastructure" problem — testing GitOps requires the code to actually exist on GitHub first, not just on your laptop, so we had to push a branch and temporarily point Argo CD at it to verify things before switching back.

**1.7 — Hello workload via GitOps.** ⬜ *Next.* We deploy one tiny test app through Argo CD to prove the GitOps loop really works end-to-end for an actual application, not just Argo CD's own setup.

**1.8 — CI v1.** ⬜ CI (Continuous Integration) means GitHub automatically runs checks on every Pull Request, catching mistakes before they reach `main`. We wire up checks for Markdown, YAML, secrets, and Kubernetes manifests, and make them a required check to merge.

**1.9 — Phase close.** ⬜ We destroy and rebuild the whole local cluster twice in a row, to prove it's genuinely reproducible — not just "worked once on my machine." We record how long it took and tag the milestone (`v0.1.0`).

## Phase 2 — Observability platform

**Goal of this phase:** give ourselves eyes — metrics, logs, traces, and a front door into the cluster.

**2.1 — kube-prometheus-stack.** ⬜ Installs Prometheus (collects metrics like CPU, memory, request counts), Alertmanager (sends alerts when something looks wrong), and Grafana (the dashboards you actually look at).

**2.2 — MinIO.** ⬜ A free, self-hosted stand-in for Amazon S3 (cloud file storage). Lets logs/traces/evidence be stored locally without touching AWS or paying anything.

**2.3 — Loki + Alloy.** ⬜ Loki stores logs (the text messages apps print); Alloy is the agent on every node that collects those logs and ships them to Loki. Together they let us search "show me every error from checkout in the last 15 minutes."

**2.4 — Tempo + OTel Collector.** ⬜ Distributed tracing follows one request as it travels through multiple services (storefront → checkout → payments), so we can see exactly where time is spent or where it broke. OpenTelemetry (OTel) is the standard for collecting this data; Tempo is where it's stored.

**2.5 — Envoy Gateway + cert-manager.** ⬜ This is the front door to the cluster — it routes incoming web traffic to the right service, using the modern Kubernetes standard (Gateway API). cert-manager automatically issues HTTPS certificates so traffic is encrypted.

**2.6 — Kyverno + baseline policies.** ⬜ Kyverno is a policy engine: it can flag or block things that break our rules (e.g. "no container may run as root," "every image must be signed"). We start in *audit* mode (report only) before switching to *enforce* (actually block) later.

**2.7 — Alertmanager routing.** ⬜ Configures *where* alerts go once Prometheus fires them — which ones are urgent vs. informational — and lays the groundwork for routing the important ones to our AI pipeline in Phase 4.

**2.8 — Dashboards as code.** ⬜ Instead of manually clicking around Grafana to build dashboards (which get lost or forgotten), we define them as files committed to Git, so they're versioned and load automatically.

**2.9 — Phase close.** ⬜ Confirm we can see metrics, logs, and traces for a test workload all in one place, capture screenshots as proof, tag the milestone (`v0.2.0`).

## Phase 3 — Demo workloads & SLOs

**Goal of this phase:** build the actual application we're going to babysit — and give it the ability to break on purpose.

**3.1 — Service scaffolds (Go).** ⬜ We write three small Go microservices — `storefront`, `checkout`, `payments` — that call each other in a chain, like a simplified e-commerce backend.

**3.2 — Instrumentation.** ⬜ Adds the code hooks that emit metrics, structured logs, and traces from each service — the raw material Phase 2's tools will collect and display.

**3.3 — Call chain + Redis.** ⬜ Wires the three services together and adds Redis (a fast in-memory database) so `checkout` has something realistic to depend on — and something realistic to fail when Redis has problems.

**3.4 — Fault-flag matrix.** ⬜ Adds hidden "break me" switches to each service (crash on startup, leak memory, hang, return errors) — off by default, turned on only deliberately, so we can safely rehearse real incidents.

**3.5 — k6 loadgen.** ⬜ k6 is a load-testing tool. We run it continuously to generate realistic background traffic, so our dashboards and alerts have real data to react to.

**3.6 — CI build chain.** ⬜ Every time we change a service, CI automatically builds its container image, scans it for known vulnerabilities, digitally signs it, and pushes it to a registry — so we always know exactly what's running and that it hasn't been tampered with.

**3.7 — Manifests + NetworkPolicies.** ⬜ Writes the actual Kubernetes YAML to deploy these services, with strict network rules: deny everything by default, only allow the exact connections each service actually needs.

**3.8 — SLOs live.** ⬜ We define an SLO (reliability promise) per service and set up alerts that fire *before* we badly break that promise, not after.

**3.9 — Service catalog + runbooks.** ⬜ We write down, in a structured way, what each service does, who owns it, and how to diagnose common problems. This becomes background knowledge we hand to the AI in Phase 4.

**3.10 — Phase close.** ⬜ Confirm every fault flag actually triggers its expected alert, tag the milestone (`v0.3.0`).

## Phase 4 — AIOps analysis path

**Goal of this phase:** teach an AI to investigate incidents — read-only, no ability to change anything yet.

**4.1 — Contracts v1.** ⬜ Before writing any AI code, we define the exact data shapes (JSON schemas) for things like "an incident report" or "an AI verdict" — like designing a form before asking someone to fill it out. This keeps the AI's output predictable and checkable by code, not just by eye.

**4.2 — Orchestrator scaffold.** ⬜ The "orchestrator" is the service that runs the whole incident pipeline. We build a first version, plus a local test setup that fakes the AI so we can develop quickly without paying for real API calls.

**4.3 — Intake.** ⬜ Teaches the orchestrator to receive alerts and group related ones together, so 10 alerts about the same outage become 1 incident, not 10 separate ones.

**4.4 — Evidence collectors.** ⬜ Code that automatically gathers everything relevant to an incident — metrics, logs, Kubernetes state, recent deploys — into a single "evidence dossier," with secrets/sensitive data scrubbed out first.

**4.5 — LLM client.** ⬜ The actual connection to Claude. We use prompt caching (reusing the unchanging parts of a prompt to save money) and hard spending limits per incident and per month, so costs can never run away.

**4.6 — Validation gauntlet + publication.** ⬜ We never trust the AI's answer blindly — we check it's well-formed, makes sense, and confident enough before publishing it. If anything looks wrong, or the AI is unavailable, we hand off to a human instead of guessing.

**4.7 — In-cluster wiring.** ⬜ Connects all of this for real, inside the cluster: an actual alert now actually reaches the orchestrator and produces an actual AI report.

**4.8 — Eval harness.** ⬜ This is how we "grade" the AI: a set of recorded practice incidents with known correct answers, so we can measure — and catch regressions in — how often it identifies the right cause and the right fix.

**4.9 — Phase close.** ⬜ Measure the AI's accuracy against our target, confirm it still has zero permission to change anything in the cluster (strictly read-only so far), tag the milestone (`v0.4.0`).

## Phase 5 — AIOps remediation

**Goal of this phase:** let the AI actually fix things — safely, with humans in the loop for anything risky.

**5.1 — Executor scaffold.** ⬜ A brand-new, separate service (the "executor") is the *only* thing in the whole system allowed to change the cluster. Splitting it from the orchestrator (which only reads and analyzes) limits the damage if anything ever goes wrong.

**5.2 — Policy gauntlet.** ⬜ Before running any action, the executor re-checks everything itself: is the kill switch on? Is this action even on our approved list? Is it within safe limits? Have we already tried this recently? It never blindly trusts what the AI suggested.

**5.3 — Tier-0 playbooks.** ⬜ Our safest, fully-automatic fixes — like "restart this crashed service" — that the executor can run immediately without asking a human, because they're low-risk and reversible.

**5.4 — Kill switch.** ⬜ One simple way to instantly disable *all* automated actions, checked before every single one — our emergency brake.

**5.5 — Tier-1 PR flow.** ⬜ Riskier fixes (like rolling back a bad deployment) aren't run directly — the AI opens a Pull Request instead, and a human has to review and merge it, exactly like a normal code change.

**5.6 — Verification loop.** ⬜ After any fix, we wait and check: did the alert actually go away? If not, we escalate to a human instead of assuming success.

**5.7 — Postmortem drafts.** ⬜ After each incident, the AI writes a first draft of the "what happened and why" report as a Pull Request, which a human reviews and finalizes.

**5.8 — Operator API.** ⬜ A simple API so a human can see open incidents, approve or reject pending actions, and check the kill switch — the human control panel.

**5.9 — Phase close.** ⬜ Prove the full loop works end-to-end, locally: inject a failure, watch it get detected, diagnosed, fixed, and verified automatically — in under 15 minutes, with zero human input. Tag the milestone (`v0.5.0`).

## Phase 6 — Cloud validation

**Goal of this phase:** take it to the real cloud — briefly, cheaply, and carefully. This is the first phase where we spend real money.

**6.1 — FinOps pre-flight.** ⬜ Before spending a single cent on AWS, we set up spending alerts and triple-check our safety nets, so there's no chance of an unpleasant surprise bill.

**6.2 — State backend.** ⬜ Terraform (the tool that creates our cloud infrastructure) needs a place to remember what it already built. We set up a private, versioned storage bucket for that.

**6.3 — Modules.** ⬜ We write the actual Terraform code, structured as small reusable pieces (network, cluster, storage, etc.), and deliberately leave out anything expensive we don't need — like a NAT Gateway.

**6.4 — Session tooling.** ⬜ Scripts to spin cloud infrastructure *up*, and just as importantly, reliably tear it back *down* — plus a "sweep" script that double-checks nothing billable got left behind.

**6.5 — Cloud secrets/identity.** ⬜ Wires up secure, short-lived access to AWS (no permanent passwords or keys stored anywhere) using modern identity federation.

**6.6 — Session 1: shakeout.** ⬜ Our first real trial run on actual AWS infrastructure. Expect some things that worked fine locally to behave differently in the cloud — this session finds and fixes those.

**6.7 — Session 2: validation.** ⬜ A clean, full run of our entire test suite against real AWS, proving the platform genuinely works outside our laptop — then tear everything down and confirm zero leftover costs.

**6.8 — Phase close.** ⬜ Tag the milestone (`v0.6.0`). From here on, our AWS bill is a real (tiny) number instead of zero.

## Phase 7 — Production simulation & evidence

**Goal of this phase:** show it off.

**7.1 — Demo runbook.** ⬜ Scripts out exactly which failures we'll trigger, in what order, during a live demo — and rehearses it locally first.

**7.2 — Demo session on EKS.** ⬜ Runs that scripted demo for real on AWS, recording screenshots and video as proof.

**7.3 — Postmortem corpus.** ⬜ Collects at least 5 real postmortem write-ups from actual incidents we caused and fixed during testing.

**7.4 — Public story.** ⬜ Writes the README/case study that explains the whole project to an outside reader — think of it as the trailer for everything we built.

**7.5 — Phase close.** ⬜ Checks every original goal from the plan is actually met, confirms total spend stayed under budget, tags the final release (`v0.7.0`).

## Phase 8 — Stretch (optional)

⬜ Bonus round, picked up only after everything else is solid: chaos testing (randomly breaking things instead of scripted faults), Slack-based approvals instead of just PRs, smarter AI context (finding similar past incidents automatically), and a couple of other nice-to-haves. Each one gets its own mini-plan before we touch it.
