# Workloads (placeholder)

First-party workloads, synced by Argo CD, each with its own Application under [`gitops/bootstrap/apps/`](../bootstrap/apps/):

- A minimal hello-world workload lands here at GUIDE.md step 1.7, to prove the GitOps loop end-to-end.
- `apps-demo/` (storefront, checkout, payments, redis, loadgen) lands in Phase 3.
- `aiops/` (orchestrator, executor) lands in Phase 4-5.

Same `base` + `overlays/{local,dev,demo}` shape as everything else ([`agents/repository.md`](../../agents/repository.md)).
