SHELL := /bin/bash
.DEFAULT_GOAL := help

# Every invocation runs through the pinned toolchain (.mise.toml),
# regardless of whether the caller's shell has mise activated. This
# is what CI relies on too.
MISE := mise
RUN  := $(MISE) exec --

# yamllint has no clean mise-native pin (see .mise.toml) — version
# pinned here, run via uvx (uv is mise-pinned).
YAMLLINT_VERSION := 1.38.0

.PHONY: help tools bootstrap destroy-local test \
        lint lint-markdown lint-yaml lint-secrets lint-manifests

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

tools: ## Install the pinned toolchain
	$(MISE) trust
	$(MISE) install

## --- Not yet implemented — land with their GUIDE.md steps ---

bootstrap: ## Bring up the local platform: Kind + Argo CD + app-of-apps (GUIDE.md step 1.4+)
	@echo "make bootstrap: not implemented yet — see GUIDE.md Phase 1, steps 1.4-1.7." >&2
	@exit 1

destroy-local: ## Tear down the local Kind cluster (GUIDE.md step 1.4+)
	@echo "make destroy-local: not implemented yet — see GUIDE.md Phase 1, step 1.4." >&2
	@exit 1

test: ## Run the test suite (GUIDE.md Phase 1 close / tests/e2e)
	@echo "make test: not implemented yet — see GUIDE.md Phase 1, step 1.9 and tests/e2e." >&2
	@exit 1

## --- Static checks (live now) ---

lint: lint-markdown lint-yaml lint-secrets lint-manifests ## Run all static checks

lint-markdown: ## Lint Markdown files
	$(RUN) markdownlint-cli2 "**/*.md" "#.git" "#node_modules"

lint-yaml: ## Lint YAML files
	$(RUN) uvx yamllint==$(YAMLLINT_VERSION) -c .yamllint.yaml .

lint-secrets: ## Scan for leaked secrets across history
	$(RUN) gitleaks detect --no-banner --source .

lint-manifests: ## Validate kustomize overlays with kubeconform (no-op until gitops/ exists)
	@if [ ! -d gitops ]; then \
		echo "lint-manifests: gitops/ not created yet — see GUIDE.md step 1.6+. Skipping."; \
		exit 0; \
	fi; \
	status=0; \
	for overlay in $$(find gitops -type d -exec sh -c '[ "$$(basename "$$(dirname "$$1")")" = "overlays" ]' _ {} \; -print); do \
		echo "==> kustomize build + kubeconform: $$overlay"; \
		$(RUN) kustomize build "$$overlay" | $(RUN) kubeconform -strict -summary || status=1; \
	done; \
	exit $$status
