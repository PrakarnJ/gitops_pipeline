# gitops_pipeline — local GitOps platform

A self-contained local platform that runs a full CI/CD GitOps loop on your laptop
using **Docker, kind, Helm, Terraform, Terragrunt, ArgoCD, Harbor, and
ingress-nginx**. Bring the whole stack up with one command, then onboard any
project with the standard template in [`templates/project-template/`](templates/project-template/).

```
dev commits ─▶ docker build ─▶ trivy scan ─▶ push to Harbor
                                                  │
                  bump image.tag in helm values, commit to git
                                                  │
                        ArgoCD auto-sync ─▶ deploy to kind cluster
                                                  │
                        ingress-nginx serves it at <app>.localtest.me
```

## How it fits together

| Layer | Tool | What it does |
|-------|------|--------------|
| Cluster | **kind** | Single-node Kubernetes in Docker |
| IaC | **Terraform + Terragrunt** | Create the cluster and install all platform components |
| Ingress | **ingress-nginx** | Routes `*.localtest.me` (host ports 80/443) into the cluster |
| Registry | **Harbor** | Private image registry the cluster pulls from |
| GitOps | **ArgoCD** | Watches git and reconciles workloads (app-of-apps) |
| Packaging | **Helm** | App charts ArgoCD renders |

**Terragrunt owns the platform** (cluster → ingress-nginx → {Harbor, ArgoCD}, in
dependency order). **ArgoCD owns the workloads** — never the platform components.

## Prerequisites

Install: `docker`, `kind`, `kubectl`, `helm`, `terraform`, `terragrunt`, `yq`,
`trivy`, `git`. Run `make preflight` to check.

**Harbor over plain HTTP** needs two one-time settings so push (host) and pull
(node) agree:

1. **Host Docker daemon** — add Harbor to `insecure-registries`
   (Docker Desktop → Settings → Docker Engine):
   ```json
   { "insecure-registries": ["harbor.localtest.me"] }
   ```
   Apply & restart Docker.
2. **Node containerd** — already handled: `kind/certs.d/harbor.localtest.me/hosts.toml`
   is mounted into the kind node.

> `*.localtest.me` resolves to `127.0.0.1` via public DNS — no `/etc/hosts` edits.
> **Offline?** Add `127.0.0.1 argocd.localtest.me harbor.localtest.me sample.localtest.me`
> to `/etc/hosts`.

## Bring it up

```bash
# 1. Point the GitOps manifests at a git remote ArgoCD can reach (GitHub by default).
#    ArgoCD clones from a URL — it cannot read your local working directory.
git init && git add -A && git commit -m "init"
git remote add origin https://github.com/<you>/gitops_pipeline.git
make set-repo REPO=https://github.com/<you>/gitops_pipeline.git
git add -A && git commit -m "set repo url" && git push -u origin main

# 2. Stand up the cluster + platform (one command) and bootstrap GitOps.
make up

# 3. Get URLs + credentials.
make creds
```

`make up` runs `terragrunt run-all apply` (cluster → ingress → Harbor → ArgoCD)
then applies the app-of-apps root.

> **First run must be `apply`, not `plan`** — a from-scratch plan can't reach a
> cluster that doesn't exist yet.

Verify:
```bash
make kubeconfig
kubectl get pods -A          # ingress-nginx, harbor, argocd all Running
```
Open `http://argocd.localtest.me` and `http://harbor.localtest.me`.

## Deploy the bundled sample

```bash
make sample
```
Builds the demo app, scans it, pushes to Harbor, bumps the tag in
`gitops/applications/sample-app.yaml`, and commits. ArgoCD syncs; then:
```bash
curl http://sample.localtest.me/        # → hello from project-template
```

## Onboard a new project

1. Copy the template:
   ```bash
   cp -r templates/project-template/ ../my-service && cd ../my-service
   ```
2. Edit the `DEV EDITS` markers in `helm/app/values.yaml` and `argocd/application.yaml`
   (app name, image repo `harbor.localtest.me/library/<app>`, host `<app>.localtest.me`).
   Full checklist: [`templates/project-template/README.md`](templates/project-template/README.md).
3. Register with ArgoCD — copy your `argocd/application.yaml` into this repo's
   `gitops/applications/<app>.yaml` and push; the app-of-apps picks it up.
4. Build & ship locally:
   ```bash
   docker login harbor.localtest.me            # admin / Harbor12345
   make all IMAGE=harbor.localtest.me/library/<app>
   git commit -am "deploy <app> [skip ci]" && git push
   ```
   ArgoCD reconciles and the app appears at `http://<app>.localtest.me`.

## CI note

The Makefiles are the **runner-agnostic** CI core (build → scan → push → bump).
`templates/project-template/ci/pipeline.yml` is a **reference** GitHub Actions
workflow; it does **not** work against this local platform because a
GitHub-hosted runner cannot reach `harbor.localtest.me`. Run the `make` targets
locally, or wire a self-hosted runner / cloud-reachable Harbor for real CI. The
same `make` targets map directly to GitLab CI and Jenkins.

## Tear down

```bash
make down        # terragrunt destroy, then `kind delete cluster`
```

## Notes & hardening

- **Harbor is HTTP + default admin password** locally. For anything shared:
  enable TLS (`platform/harbor/values.yaml` → `expose.tls.enabled: true`, trust
  the CA on host + node) and change `harborAdminPassword`.
- **`library` project is public** (anonymous pull) so pods need no
  `imagePullSecrets`. For private pulls, seed a `regcred` secret per namespace.
- **ingress-nginx upstream chart is archived** (Mar 2026). Fine for a local lab;
  plan a migration for long-lived use.
- **Fully offline / no GitHub?** Run Gitea in-cluster and point `repoURL` at its
  in-cluster Service URL (not built here).

## Layout

```
kind/         kind cluster config + containerd registry trust
terraform/    reusable modules: kind-cluster, helm-release
live/         Terragrunt live tree (the local environment)
platform/     Helm values for ingress-nginx, Harbor, ArgoCD
gitops/       app-of-apps root + child Applications + bundled sample chart
templates/    the standard per-project template
```
