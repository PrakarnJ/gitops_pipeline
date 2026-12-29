# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A **local GitOps platform** that runs a full CI/CD loop on a laptop: Docker, kind,
Helm, Terraform, Terragrunt, ArgoCD, Harbor, ingress-nginx. It is not an
application — it is the infrastructure + templates that deploy applications. See
`README.md` for the user-facing guide.

## Architecture (the big picture)

Two ownership boundaries that must not blur:

- **Terragrunt owns the platform.** `terraform/modules/{kind-cluster,helm-release}`
  + the `live/local/*` units create the cluster and install ingress-nginx, Harbor,
  and ArgoCD. ArgoCD must never manage these.
- **ArgoCD owns the workloads.** `gitops/` is an app-of-apps: `root-app.yaml`
  recurses over `gitops/applications/`, each child `Application` points at a Helm
  chart. ArgoCD installs apps only.

**Terragrunt dependency DAG** (apply order): `cluster → ingress-nginx → {harbor, argocd}`.
The two leaves apply in parallel. `make down` reverses it.

**The provider-dependency fix (critical, don't regress):** the kind cluster lives
in its own Terragrunt unit (`live/local/cluster`) and exports endpoint + client
cert/key + CA as outputs. The Helm units receive those as *input variables* via
`dependency.cluster.outputs`, and `live/local/_helm_provider.hcl` generates the
helm/kubernetes providers from `var.*` only. Provider config never references a
resource attribute — that is what avoids "Provider configuration depends on
resource attributes". If you add a platform component, copy an existing Helm
unit; never put a `kind_cluster` resource in the same module as a Helm provider.

**Local networking invariants:**
- **Single-node cluster only** (`worker_count = 0`). The Harbor pull path relies on
  `harbor.localtest.me → 127.0.0.1:443 → ingress` landing on the node that runs
  ingress-nginx. Workers break pulls.
- **`*.localtest.me`** resolves to 127.0.0.1; kind maps host 80/443 to the node;
  ingress-nginx is pinned to the control-plane via `hostPort` + the
  `ingress-ready=true` node label.
- **Harbor is plain HTTP.** Both sides must agree: host Docker
  `insecure-registries` (push) and the node's `kind/certs.d/.../hosts.toml` (pull).

**Terraform state** is local, per-unit — each `live/local/<unit>/terraform.tfstate`
lives alongside its `terragrunt.hcl`. There is no remote backend.

## GitOps contract

- **Image tags are the git short SHA, never `latest`** — immutable tags are what
  let ArgoCD detect a diff. The bundled sample's live tag is the inline
  `helm.values` `tag:` in `gitops/applications/sample-app.yaml`; per-project, it's
  `image.tag` in that project's `helm/app/values.yaml`. CI/`make` rewrites exactly
  that one line and commits.
- **ArgoCD reads from a git remote, not the working tree.** `repoURL` must point at
  a reachable repo (GitHub default). Run `make set-repo REPO=<url>` before `make up`.
- **Tag-bump commits must include `[skip ci]`** to prevent CI from triggering on
  its own tag-bump commits and creating an infinite loop.

## First-time setup order

```bash
# Required before make up — stamps your repo URL across all GitOps manifests.
make set-repo REPO=https://github.com/<you>/gitops_pipeline.git
git add -A && git commit -m "set repo url" && git push -u origin main

make up          # provision cluster + platform, bootstrap app-of-apps
make creds       # print URLs + admin credentials
```

ArgoCD (`http://argocd.localtest.me`) admin password is fetched at runtime by
`make creds`. Harbor (`http://harbor.localtest.me`) default login: `admin / Harbor12345`.

## Common commands

```bash
make up        # provision cluster + platform, bootstrap app-of-apps
make down      # destroy platform (then kind delete cluster)
make creds     # print URLs + admin credentials
make sample    # build/scan/push demo, bump tag, commit → ArgoCD deploys
make set-repo REPO=<url>   # stamp repo URL into GitOps manifests (run once before make up)
make kubeconfig            # re-export kind kubeconfig if kubectl loses context
make preflight             # check required CLIs

cd live/local && terragrunt run-all apply --non-interactive   # what `make up` wraps
terragrunt run-all plan --non-interactive                     # only AFTER cluster exists

helm lint gitops/charts/sample-app
helm template templates/project-template/helm/app
terraform fmt -recursive terraform/
terragrunt hclfmt
```

**Project template Makefile** (run inside a per-project directory copied from `templates/project-template/`):

```bash
make all IMAGE=harbor.localtest.me/library/<app>   # build → scan → push → bump values.yaml
make bump IMAGE=... TAG=<sha>                       # just rewrite image.tag in values.yaml
```

## Adding a new workload

1. Copy `templates/project-template/` into your project repo.
2. Edit the `DEV EDITS` markers in `helm/app/values.yaml` and `argocd/application.yaml`.
3. Drop your `argocd/application.yaml` into this repo's `gitops/applications/<app>.yaml`
   and push — the app-of-apps picks it up automatically on the next ArgoCD sync.
4. Build and ship: `make all IMAGE=harbor.localtest.me/library/<app>` then commit
   `helm/app/values.yaml` with `[skip ci]` and push.

## Gotchas

- **First bring-up must be `apply`, not `plan`** — `plan` from scratch can't reach
  a nonexistent cluster (`mock_outputs` cover validate/plan rendering only).
- **`make set-repo` must run before `make up`** — `bootstrap-gitops` will abort
  if `gitops/root-app.yaml` still contains the `CHANGE_ME` placeholder.
- **CI workflow doesn't run locally** — a GitHub-hosted runner can't reach
  `harbor.localtest.me`. `templates/project-template/ci/pipeline.yml` is a
  reference; the Makefiles are the real local executor.
- **ingress-nginx chart is archived upstream** (Mar 2026); pinned `4.14.3`, fine
  for a lab, flag for long-lived use.
- **Pinned chart versions** (ingress-nginx 4.14.3, harbor 1.19.1, argo-cd 9.5.20,
  tehcyx/kind ~>0.11, helm provider ~>3.0) are intentionally exact — bump
  deliberately, not incidentally.
- **Offline?** Add `127.0.0.1 argocd.localtest.me harbor.localtest.me sample.localtest.me`
  to `/etc/hosts` — `*.localtest.me` normally resolves via public DNS.
- **tehcyx/kind exports PEM directly** — do not `base64decode` cert outputs in
  `_helm_provider.hcl`; the kind provider already emits raw PEM.
