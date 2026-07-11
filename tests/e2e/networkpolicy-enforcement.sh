#!/usr/bin/env bash
# Proves the cluster's CNI actually enforces NetworkPolicy — the reason
# Calico was chosen over Kind's default kindnet CNI (agents/stack.md,
# agents/security.md). Not a general test framework: a single, direct
# assertion that regresses loudly if the CNI or policy stack ever
# silently stops enforcing.
#
# 1. Two pods in a scratch namespace; confirm client can reach server.
# 2. Apply a default-deny ingress NetworkPolicy.
# 3. Confirm client can no longer reach server.
# 4. Clean up regardless of outcome.
set -euo pipefail

NS="netpol-enforcement-test"
MISE="mise"
RUN=("${MISE}" exec --)
KUBECTL=("${RUN[@]}" kubectl)

log() { printf '\033[36m==>\033[0m %s\n' "$1"; }
fail() {
	echo "FAIL: $1" >&2
	exit 1
}

cleanup() {
	"${KUBECTL[@]}" delete namespace "${NS}" --ignore-not-found --wait=false >/dev/null 2>&1 || true
}
trap cleanup EXIT

log "Creating scratch namespace and workloads"
"${KUBECTL[@]}" create namespace "${NS}" >/dev/null
"${KUBECTL[@]}" run server -n "${NS}" --image=nginx:1.27-alpine \
	--labels="app=server" --port=80 >/dev/null
"${KUBECTL[@]}" run client -n "${NS}" --image=busybox:1.36 \
	--labels="app=client" --command -- sleep 3600 >/dev/null

log "Waiting for pods to be ready"
"${KUBECTL[@]}" wait -n "${NS}" --for=condition=Ready pod/server --timeout=90s >/dev/null
"${KUBECTL[@]}" wait -n "${NS}" --for=condition=Ready pod/client --timeout=90s >/dev/null

# `kubectl run` doesn't create a Service, so there's no DNS entry for
# "server" — use the pod IP directly. That's also the more honest test:
# this checks CNI-level packet enforcement, not DNS/Service plumbing.
SERVER_IP="$("${KUBECTL[@]}" get pod server -n "${NS}" -o jsonpath='{.status.podIP}')"
[ -n "${SERVER_IP}" ] || fail "could not read server pod IP"

log "Baseline: client -> server (${SERVER_IP}) must succeed (no policy applied yet)"
if ! "${KUBECTL[@]}" exec -n "${NS}" client -- wget -q -T 5 -O /dev/null "http://${SERVER_IP}"; then
	fail "baseline connectivity check failed before any NetworkPolicy was applied — cluster networking itself is broken, not what this test is checking"
fi
log "Baseline OK: client reached server"

log "Applying default-deny ingress NetworkPolicy"
"${KUBECTL[@]}" apply -n "${NS}" -f - <<'EOF' >/dev/null
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
spec:
  podSelector: {}
  policyTypes:
    - Ingress
EOF

log "Asserting client -> server is now blocked"
if "${KUBECTL[@]}" exec -n "${NS}" client -- wget -q -T 5 -O /dev/null "http://${SERVER_IP}" 2>/dev/null; then
	fail "client reached server AFTER a default-deny NetworkPolicy was applied — the CNI is not enforcing NetworkPolicy (see agents/stack.md for why Calico, not kindnet, is required)"
fi
log "PASS: NetworkPolicy blocked traffic as expected — Calico is enforcing policy"
