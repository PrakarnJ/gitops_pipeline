# gitops_pipeline — local platform orchestration.
#
#   make up        bring up kind + ingress-nginx + Harbor + ArgoCD, bootstrap GitOps
#   make down      tear the whole platform down
#   make creds     print URLs + admin credentials
#   make sample    build/scan/push the demo app and let ArgoCD deploy it
#   make set-repo  REPO=<git-url>  stamp your repo URL into the GitOps manifests
#   make preflight check required tools are installed
#
# Prereqs: docker, kind, kubectl, helm, terraform, terragrunt, yq, trivy, git.

CLUSTER      ?= platform-local
CONTEXT      ?= kind-$(CLUSTER)
LIVE         ?= live/local
SAMPLE_IMAGE ?= harbor.localtest.me/library/sample-app
SAMPLE_APP   ?= gitops/applications/sample-app.yaml
TAG          ?= dev-$(shell git rev-parse --short HEAD 2>/dev/null || echo manual)

.PHONY: up down creds sample set-repo preflight bootstrap-gitops kubeconfig

## preflight: verify required CLIs are present
preflight:
	@for bin in docker kind kubectl helm terraform terragrunt yq trivy git; do \
	  command -v $$bin >/dev/null 2>&1 || { echo "MISSING: $$bin"; exit 1; }; \
	done
	@echo "All required tools found."
	@docker info 2>/dev/null | grep -q "harbor.localtest.me" || \
	  echo "WARNING: add 'harbor.localtest.me' to Docker daemon insecure-registries (see README)."

## up: provision cluster + platform via Terragrunt, then bootstrap the app-of-apps
up: preflight
	cd $(LIVE) && terragrunt run-all apply --non-interactive
	$(MAKE) kubeconfig          # ensure the kind-$(CLUSTER) context exists for kubectl
	$(MAKE) bootstrap-gitops
	@echo "Platform up. Run 'make creds' for URLs and logins."

## bootstrap-gitops: apply the app-of-apps root (after ArgoCD is installed)
bootstrap-gitops:
	@grep -q "CHANGE_ME" gitops/root-app.yaml && \
	  { echo "ERROR: set your repo first → make set-repo REPO=<git-url>"; exit 1; } || true
	kubectl --context $(CONTEXT) apply -f gitops/root-app.yaml

## down: destroy the platform (reverse DAG); falls back to deleting the cluster
down:
	-cd $(LIVE) && terragrunt run-all destroy --non-interactive
	-kind delete cluster --name $(CLUSTER)

## creds: print access URLs and admin credentials
creds:
	@echo "ArgoCD:  http://argocd.localtest.me"
	@echo "  user:  admin"
	@printf "  pass:  "; kubectl --context $(CONTEXT) -n argocd get secret argocd-initial-admin-secret \
	  -o jsonpath='{.data.password}' 2>/dev/null | base64 -d; echo
	@echo "Harbor:  http://harbor.localtest.me  (admin / Harbor12345)"
	@echo "Sample:  http://sample.localtest.me"

## sample: build → scan → push the demo image, bump the tag, commit (ArgoCD deploys)
sample:
	docker build -t $(SAMPLE_IMAGE):$(TAG) templates/project-template
	-trivy image --severity HIGH,CRITICAL --exit-code 1 --ignore-unfixed $(SAMPLE_IMAGE):$(TAG)
	docker push $(SAMPLE_IMAGE):$(TAG)
	sed -i.bak 's|tag: ".*"|tag: "$(TAG)"|' $(SAMPLE_APP) && rm -f $(SAMPLE_APP).bak
	git add $(SAMPLE_APP) && git commit -m "deploy sample-app $(TAG) [skip ci]" && git push
	@echo "Pushed $(TAG). ArgoCD will sync; check http://sample.localtest.me"

## set-repo: stamp REPO into the GitOps manifests (replaces the CHANGE_ME placeholder)
set-repo:
	@test -n "$(REPO)" || { echo "usage: make set-repo REPO=https://github.com/you/gitops_pipeline.git"; exit 1; }
	@grep -rl "CHANGE_ME/gitops_pipeline.git" gitops | while read f; do \
	  sed -i.bak 's|https://github.com/CHANGE_ME/gitops_pipeline.git|$(REPO)|g' "$$f" && rm -f "$$f.bak"; \
	  echo "updated $$f"; \
	done

## kubeconfig: point kubectl at the kind cluster
kubeconfig:
	kind export kubeconfig --name $(CLUSTER)
	@echo "kubectl context set to $(CONTEXT)"
