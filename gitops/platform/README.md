# Platform add-ons (placeholder)

Third-party platform components — observability stack, Envoy Gateway, Kyverno, External Secrets Operator — land here starting Phase 2 ([`agents/roadmap.md`](../../agents/roadmap.md)).

Each component follows `<component>/{base,overlays/{local,dev,demo}}` per [`agents/repository.md`](../../agents/repository.md) and [`agents/environments.md`](../../agents/environments.md), synced by its own Argo CD Application under [`gitops/bootstrap/apps/`](../bootstrap/apps/).
