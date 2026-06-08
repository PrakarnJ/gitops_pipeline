# `<APP_NAME>` — onboarding checklist

Copy this `project-template/` into your new project, then edit exactly the items below.

## 1. Code
- [ ] Replace `app/` with your service. Keep a `/healthz` endpoint returning `200`
      (the Kubernetes probes depend on it).
- [ ] Update `Dockerfile` if your stack isn't Go. Keep it multi-stage, non-root,
      and pin bases by digest for production.

## 2. Helm values — `helm/app/values.yaml`
- [ ] `nameOverride` → `<app>`
- [ ] `image.repository` → `harbor.localtest.me/library/<app>`
- [ ] `ingress.host` → `<app>.localtest.me`
- [ ] adjust `containerPort`, `replicaCount`, `resources` as needed
- [ ] **do NOT** hand-edit `image.tag` — CI / `make bump` owns it

## 3. ArgoCD — `argocd/application.yaml`
- [ ] `metadata.name` and `destination.namespace` → `<app>`
- [ ] `source.repoURL` → your repo
- [ ] Copy this file into the platform repo's `gitops/applications/<app>.yaml`
      (the app-of-apps will pick it up), or `kubectl apply -f argocd/application.yaml`.

## 4. Build & ship (locally)
The image tag is the git short SHA — never `latest` — so ArgoCD detects each change.

```bash
docker login harbor.localtest.me            # admin / Harbor12345 (default)
make all IMAGE=harbor.localtest.me/library/<app>   # build → scan → push → bump
git add helm/app/values.yaml && git commit -m "deploy <app> [skip ci]" && git push
```

ArgoCD (watching your repo) syncs within its poll interval; then:

```bash
curl http://<app>.localtest.me/
```

## CI note
`ci/pipeline.yml` is a **reference** GitHub Actions workflow. It will **not** run
against a local platform — a GitHub-hosted runner can't reach `harbor.localtest.me`.
Use the `make` targets locally, or wire a self-hosted runner / cloud Harbor for
real CI. The Makefile is the runner-agnostic core that GitLab CI / Jenkins reuse.

## Prerequisites (handled by the platform, one-time)
- kind node trusts `harbor.localtest.me` (containerd `hosts.toml`)
- host Docker daemon has `harbor.localtest.me` in `insecure-registries`
- ingress-nginx + ArgoCD + Harbor installed; `*.localtest.me` resolves to 127.0.0.1
- For a **private** Harbor project: seed a `regcred` imagePullSecret into your
  namespace and set `imagePullSecrets` in `values.yaml`.
