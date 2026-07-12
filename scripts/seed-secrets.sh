#!/usr/bin/env bash
# Seeds Kubernetes Secrets from a git-ignored .env file. Called by
# scripts/bootstrap.sh, right after Calico is up.
#
# Local-only: this is the dev-time stand-in for the cloud's External
# Secrets Operator (agents/security.md, agents/environments.md). Secret
# names/namespaces match what ESO will produce later, so workloads read
# the same Secret regardless of environment.
#
# Any value left as "changeme" or unset is skipped with a warning, not a
# hard failure — most of these secrets aren't consumed until a later
# phase (see .env.example for which phase needs which).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"

MISE="mise"
RUN=("${MISE}" exec --)
KUBECTL=("${RUN[@]}" kubectl)

log() { printf '\033[36m==>\033[0m %s\n' "$1"; }
warn() { printf '\033[33mWARN\033[0m %s\n' "$1"; }

if [ ! -f "${ENV_FILE}" ]; then
	echo "ERROR: ${ENV_FILE} not found." >&2
	echo "  Run: cp .env.example .env   (then fill in real values as needed)" >&2
	exit 1
fi

# shellcheck disable=SC1090
set -a
source "${ENV_FILE}"
set +a

ensure_namespace() {
	"${KUBECTL[@]}" create namespace "$1" --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null
}

# seed_secret <namespace> <secret-name> <key1>=<value1> [<key2>=<value2> ...]
# Each key=value pair whose value is empty or "changeme" is skipped. If
# every pair in the group is skipped, the Secret itself is not created —
# a Secret with no keys isn't useful and would just be confusing to find.
# Note: `kubectl apply` fully replaces the Secret's data on each run, so
# reverting a previously-real value back to "changeme" and re-seeding
# removes that key from the Secret. Treated as intentional here — this
# is a local dev convenience script, not the cloud ESO-managed path.
seed_secret() {
	local ns="$1" secret_name="$2"
	shift 2
	local args=() skipped_any=0
	for pair in "$@"; do
		local key="${pair%%=*}" value="${pair#*=}"
		if [ -z "${value}" ] || [ "${value}" = "changeme" ]; then
			warn "value for ${ns}/${secret_name}#${key} not set (still 'changeme' or empty) — skipping that key"
			skipped_any=1
			continue
		fi
		args+=("--from-literal=${key}=${value}")
	done
	if [ "${#args[@]}" -eq 0 ]; then
		warn "no real values for ${ns}/${secret_name} — not creating it yet"
		return 0
	fi
	ensure_namespace "${ns}"
	"${KUBECTL[@]}" create secret generic "${secret_name}" \
		--namespace "${ns}" \
		"${args[@]}" \
		--dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null
	if [ "${skipped_any}" -eq 1 ]; then
		log "Seeded ${ns}/${secret_name} (partially — some keys skipped, see warnings above)"
	else
		log "Seeded ${ns}/${secret_name}"
	fi
}

log "Seeding secrets from .env"

seed_secret "aiops" "orchestrator-secrets" \
	"anthropic-api-key=${ANTHROPIC_API_KEY:-}" \
	"github-pat=${GITHUB_PAT:-}"

seed_secret "platform-observability" "grafana-admin" \
	"admin-password=${GRAFANA_ADMIN_PASSWORD:-}"

seed_secret "apps-demo" "redis-auth" \
	"password=${REDIS_PASSWORD:-}"

log "Secret seeding complete"
