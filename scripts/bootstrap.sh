#!/usr/bin/env bash
# Bring up the local platform. Called by `make bootstrap`.
#
# Current scope (GUIDE.md Phase 1): Kind cluster, Calico CNI, secret
# seeding. Argo CD + app-of-apps (step 1.6) and the hello workload
# (step 1.7) land in later steps and extend this script in place —
# see agents/deployment-strategy.md for the full sequence.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="aiops-local"
KIND_CONFIG="${ROOT_DIR}/scripts/kind-config.yaml"

CALICO_VERSION="v3.32.1"
CALICO_MANIFEST_URL="https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml"
# Pinned checksum of the manifest at CALICO_VERSION — the tag is an
# immutable GitHub release, but we verify anyway rather than trust
# the network. A mismatch means the file changed or the download was
# tampered with; either way, fail loudly instead of applying it.
CALICO_MANIFEST_SHA256="a1df919d9721cf667accdc3e72848911b0cb25cfab7d2478ad0c996302c95744"

MISE="mise"
RUN=("${MISE}" exec --)

log() { printf '\033[36m==>\033[0m %s\n' "$1"; }

log "Ensuring toolchain is installed"
"${MISE}" trust "${ROOT_DIR}" >/dev/null
"${MISE}" install

if "${RUN[@]}" kind get clusters 2>/dev/null | grep -qx "${CLUSTER_NAME}"; then
	log "Kind cluster '${CLUSTER_NAME}' already exists — skipping creation"
else
	log "Creating Kind cluster '${CLUSTER_NAME}' (1 control-plane + 2 workers, default CNI disabled)"
	"${RUN[@]}" kind create cluster --config "${KIND_CONFIG}"
fi

log "Fetching Calico ${CALICO_VERSION} manifest and verifying checksum"
CALICO_MANIFEST_TMP="$(mktemp)"
trap 'rm -f "${CALICO_MANIFEST_TMP}"' EXIT
curl -fsSL "${CALICO_MANIFEST_URL}" -o "${CALICO_MANIFEST_TMP}"
ACTUAL_SHA256="$(shasum -a 256 "${CALICO_MANIFEST_TMP}" | awk '{print $1}')"
if [ "${ACTUAL_SHA256}" != "${CALICO_MANIFEST_SHA256}" ]; then
	echo "ERROR: Calico manifest checksum mismatch." >&2
	echo "  expected: ${CALICO_MANIFEST_SHA256}" >&2
	echo "  actual:   ${ACTUAL_SHA256}" >&2
	exit 1
fi

log "Installing Calico (CNI + NetworkPolicy enforcement)"
"${RUN[@]}" kubectl apply -f "${CALICO_MANIFEST_TMP}"

log "Waiting for Calico to become ready"
"${RUN[@]}" kubectl -n kube-system rollout status daemonset/calico-node --timeout=180s
"${RUN[@]}" kubectl -n kube-system rollout status deployment/calico-kube-controllers --timeout=180s

log "Waiting for all nodes to report Ready"
"${RUN[@]}" kubectl wait --for=condition=Ready nodes --all --timeout=180s

"${ROOT_DIR}/scripts/seed-secrets.sh"

log "Bootstrap (Kind + Calico + secrets) complete. Nodes:"
"${RUN[@]}" kubectl get nodes
