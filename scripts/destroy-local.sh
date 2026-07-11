#!/usr/bin/env bash
# Tear down the local Kind cluster. Called by `make destroy-local`.
set -euo pipefail

CLUSTER_NAME="aiops-local"
MISE="mise"
RUN=("${MISE}" exec --)

log() { printf '\033[36m==>\033[0m %s\n' "$1"; }

if "${RUN[@]}" kind get clusters 2>/dev/null | grep -qx "${CLUSTER_NAME}"; then
	log "Deleting Kind cluster '${CLUSTER_NAME}'"
	"${RUN[@]}" kind delete cluster --name "${CLUSTER_NAME}"
else
	log "Kind cluster '${CLUSTER_NAME}' does not exist — nothing to do"
fi
