#!/usr/bin/env bash
# Bring up the local platform. Called by `make bootstrap`.
#
# Current scope (GUIDE.md Phase 1): Kind cluster, Calico CNI, secret
# seeding, Argo CD + app-of-apps. The hello workload (step 1.7) lands
# in a later step and extends this script in place — see
# agents/deployment-strategy.md for the full sequence.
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

ARGOCD_CHART_VERSION="10.1.3" # matches argocd CLI pinned in .mise.toml (app version v3.4.5)
ARGOCD_VALUES="${ROOT_DIR}/gitops/bootstrap/argocd-values.yaml"
ROOT_APP="${ROOT_DIR}/gitops/bootstrap/root-app.yaml"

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

log "Ensuring argocd namespace exists"
"${RUN[@]}" kubectl create namespace argocd --dry-run=client -o yaml | "${RUN[@]}" kubectl apply -f - >/dev/null

log "Installing Argo CD ${ARGOCD_CHART_VERSION} via Helm (one-time; it then manages itself — see gitops/bootstrap/apps/argocd.yaml)"
"${RUN[@]}" helm repo add argo https://argoproj.github.io/argo-helm >/dev/null
"${RUN[@]}" helm repo update argo >/dev/null
"${RUN[@]}" helm upgrade --install argocd argo/argo-cd \
	--version "${ARGOCD_CHART_VERSION}" \
	--namespace argocd \
	--values "${ARGOCD_VALUES}" \
	--wait --timeout 5m

log "Applying the app-of-apps root Application"
"${RUN[@]}" kubectl apply -f "${ROOT_APP}"

log "Waiting for Argo CD to converge (root, argocd, namespaces apps all Synced + Healthy)"
for app in root argocd namespaces; do
	for _ in $(seq 1 60); do
		sync_status="$("${RUN[@]}" kubectl get application "${app}" -n argocd -o jsonpath='{.status.sync.status}' 2>/dev/null || true)"
		health_status="$("${RUN[@]}" kubectl get application "${app}" -n argocd -o jsonpath='{.status.health.status}' 2>/dev/null || true)"
		if [ "${sync_status}" = "Synced" ] && [ "${health_status}" = "Healthy" ]; then
			log "Application '${app}': Synced + Healthy"
			break
		fi
		sleep 5
	done
	if [ "${sync_status}" != "Synced" ] || [ "${health_status}" != "Healthy" ]; then
		echo "ERROR: Application '${app}' did not reach Synced+Healthy in time (sync=${sync_status:-<none>}, health=${health_status:-<none>})." >&2
		"${RUN[@]}" kubectl get application -n argocd || true
		exit 1
	fi
done

log "Bootstrap (Kind + Calico + secrets + Argo CD) complete. Nodes:"
"${RUN[@]}" kubectl get nodes
log "Argo CD Applications:"
"${RUN[@]}" kubectl get application -n argocd
log "Access the Argo CD UI with: kubectl port-forward svc/argocd-server -n argocd 8080:443"
log "Admin password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
