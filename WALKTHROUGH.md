# Step-by-Step Setup Walkthrough

Follow these phases in order. Each step shows the exact command and what a successful result looks like.

---

## Phase 0 — Install Tools & Configure Docker

### 0a — Install missing CLI tools

Run each block; each ends with a version check so you know it worked.

```bash
# kind
curl -sLo ~/.local/bin/kind https://kind.sigs.k8s.io/dl/v0.27.0/kind-linux-amd64
chmod +x ~/.local/bin/kind
kind version
# expect: kind v0.27.0 ...
```

```bash
# helm
curl -sL https://get.helm.sh/helm-v3.17.3-linux-amd64.tar.gz | tar -xz -C /tmp
mv /tmp/linux-amd64/helm ~/.local/bin/helm
helm version --short
# expect: v3.17.3+...
```

```bash
# terraform
curl -sLo /tmp/terraform.zip https://releases.hashicorp.com/terraform/1.11.4/terraform_1.11.4_linux_amd64.zip
unzip -q /tmp/terraform.zip -d /tmp/tf
mv /tmp/tf/terraform ~/.local/bin/terraform
terraform version
# expect: Terraform v1.11.4
```

```bash
# terragrunt
curl -sLo ~/.local/bin/terragrunt \
  https://github.com/gruntwork-io/terragrunt/releases/download/v0.77.21/terragrunt_linux_amd64
chmod +x ~/.local/bin/terragrunt
terragrunt --version
# expect: terragrunt version v0.77.21
```

```bash
# yq
curl -sLo ~/.local/bin/yq \
  https://github.com/mikefarah/yq/releases/latest/download/yq_linux_amd64
chmod +x ~/.local/bin/yq
yq --version
# expect: yq ... version v4.x.x
```

```bash
# trivy
mkdir -p /tmp/trivy_install
curl -sLo /tmp/trivy.tar.gz \
  https://github.com/aquasecurity/trivy/releases/download/v0.71.0/trivy_0.71.0_Linux-64bit.tar.gz
tar -xzf /tmp/trivy.tar.gz -C /tmp/trivy_install
mv /tmp/trivy_install/trivy ~/.local/bin/trivy
trivy --version
# expect: Version: 0.71.0
```

Confirm everything passes:

```bash
make preflight
# expect: All required tools found.
# (the Harbor warning is expected and handled in the next step)
```

---

### 0b — Configure Docker for Harbor (requires sudo, one-time)

Harbor runs over plain HTTP. Docker needs to be told to allow it.

```bash
# Create the daemon config file (will prompt for your password)
echo '{"insecure-registries": ["harbor.localtest.me"]}' | sudo tee /etc/docker/daemon.json

# Restart Docker to apply
sudo systemctl restart docker

# Verify it took effect
docker info | grep -A3 "Insecure Registries"
# expect: harbor.localtest.me listed
```

> **If `/etc/docker/daemon.json` already exists**, add `"harbor.localtest.me"` to
> the existing `insecure-registries` list instead of overwriting the whole file.

---

## Phase 1 — Create & Wire Up the GitHub Repo

ArgoCD reads from a remote git URL — it cannot read your local files. You must
push the repo to GitHub before running `make up`.

### 1a — Create the GitHub repo

**Option A — GitHub CLI** (if `gh` is installed):
```bash
cd /home/prakarnj/vibe_code_ws/src/gitops_pipeline

gh auth login          # only if not already logged in
gh repo create gitops_pipeline --public --source=. --remote=origin --push
# This creates the repo, adds the remote, and pushes in one step.
```

**Option B — Manual** (via browser):
1. Go to <https://github.com/new>
2. Name it `gitops_pipeline`, choose Public or Private, click **Create repository**
3. Then in your terminal:
```bash
cd /home/prakarnj/vibe_code_ws/src/gitops_pipeline

git remote add origin https://github.com/<YOUR_USERNAME>/gitops_pipeline.git
git push -u origin main
```

After either option, confirm with:
```bash
git remote -v
# expect: origin  https://github.com/<you>/gitops_pipeline.git  (fetch/push)
```

---

### 1b — Stamp your repo URL into the GitOps manifests

```bash
cd /home/prakarnj/vibe_code_ws/src/gitops_pipeline

make set-repo REPO=https://github.com/<YOUR_USERNAME>/gitops_pipeline.git
```

What this does: replaces the `CHANGE_ME` placeholder in both:
- `gitops/root-app.yaml` (the app-of-apps root ArgoCD reads)
- `gitops/applications/sample-app.yaml` (the sample workload)

Verify:
```bash
grep repoURL gitops/root-app.yaml gitops/applications/sample-app.yaml
# expect: both lines show YOUR actual GitHub URL, not CHANGE_ME
```

---

### 1c — Commit and push the updated manifests

```bash
git add gitops/root-app.yaml gitops/applications/sample-app.yaml
git commit -m "set repo url"
git push
```

> **This push is required before `make up`.**
> ArgoCD clones from GitHub on startup — if the manifests with your URL aren't
> pushed, ArgoCD will get the old `CHANGE_ME` URL and fail to sync.

---

## Phase 2 — Bring Up the Platform

### 2a — Run `make up`

```bash
cd /home/prakarnj/vibe_code_ws/src/gitops_pipeline
make up
```

This single command runs in sequence:
1. **Preflight** — checks all CLIs
2. **`terragrunt run-all apply`** — creates the cluster and installs platform components in this order:
   - `cluster` → kind single-node Kubernetes
   - `ingress-nginx` → routes `*.localtest.me` (host ports 80/443) into the cluster
   - `harbor` + `argocd` (in parallel) → private image registry and GitOps controller
3. **`kubeconfig`** — sets `kubectl` to talk to the new cluster
4. **`bootstrap-gitops`** — applies `gitops/root-app.yaml`, registering the app-of-apps

**Expected duration:** 5–15 minutes on first run (downloads Helm charts and container images).

> **Common issue:** If it fails mid-way, run `make up` again — Terragrunt is idempotent.
> If ArgoCD complains about `CHANGE_ME`, you skipped step 1c — push first, then re-run.

---

### 2b — Verify all pods are healthy

```bash
kubectl get pods -A
```

Wait until every pod in these namespaces shows `Running` (or `Completed` for jobs):
- `ingress-nginx`
- `harbor`
- `argocd`

If any pod is stuck in `Pending` or `CrashLoopBackOff`, check with:
```bash
kubectl describe pod <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace>
```

---

### 2c — Get credentials and open the UIs

```bash
make creds
```

Expected output:
```
ArgoCD:  http://argocd.localtest.me
  user:  admin
  pass:  <fetched from cluster secret>
Harbor:  http://harbor.localtest.me  (admin / Harbor12345)
Sample:  http://sample.localtest.me
```

Open in your browser:
- **ArgoCD** → `http://argocd.localtest.me` — you should see the `root` Application (Synced)
- **Harbor** → `http://harbor.localtest.me` — log in with `admin / Harbor12345`

---

## Phase 3 — Deploy the Sample App

### 3a — Log in to Harbor from Docker

```bash
docker login harbor.localtest.me
# Username: admin
# Password: Harbor12345
```

---

### 3b — Run `make sample`

```bash
cd /home/prakarnj/vibe_code_ws/src/gitops_pipeline
make sample
```

This runs in sequence:
1. `docker build` — builds the image in `templates/project-template/` with tag `dev-<git-sha>`
2. `trivy scan` — vulnerability gate (HIGH/CRITICAL); exits 1 if unfixed vulns found
3. `docker push` — pushes the image to your local Harbor
4. `sed` — rewrites the `tag:` line in `gitops/applications/sample-app.yaml`
5. `git commit + push` — ArgoCD sees the new tag and auto-syncs

---

### 3c — Watch ArgoCD sync the sample app

In the ArgoCD UI (`http://argocd.localtest.me`):
- Click on the **sample-app** Application
- Watch it transition to **Synced / Healthy** (takes ~1–2 minutes after the push)

Or watch from the terminal:
```bash
kubectl get pods -n sample -w
# expect: sample-app-<hash>  Running
```

---

### 3d — Verify the app is live

```bash
curl http://sample.localtest.me/
# expect: hello from project-template
```

That's the full loop: code → image → Harbor → ArgoCD → cluster → reachable via ingress.

---

## Quick Verification Checklist

| What | Command | Expected result |
|------|---------|-----------------|
| All tools | `make preflight` | All required tools found. |
| Cluster node | `kubectl get nodes` | 1 node, `Ready` |
| Platform pods | `kubectl get pods -A` | All `Running` |
| Harbor UI | `curl -s -o /dev/null -w "%{http_code}" http://harbor.localtest.me` | `200` |
| ArgoCD UI | `curl -s -o /dev/null -w "%{http_code}" http://argocd.localtest.me` | `200` |
| Sample app | `curl http://sample.localtest.me/` | `hello from project-template` |

---

## Tear Down (when you're done)

```bash
make down
```

Runs `terragrunt run-all destroy` (removes Harbor, ArgoCD, ingress-nginx) then
`kind delete cluster` (removes the Kubernetes cluster and all its data).

---

## Key Rules to Remember

| Rule | Why it matters |
|------|---------------|
| Run `make set-repo` before `make up` | `bootstrap-gitops` aborts if `CHANGE_ME` is still in `root-app.yaml` |
| Push to GitHub before `make up` | ArgoCD clones from the remote — local files are invisible to it |
| Never add kind workers | Harbor pulls break on multi-node (they rely on a single-node path through ingress) |
| First run must be `apply`, not `plan` | `plan` can't reach a cluster that doesn't exist yet |
| Tag-bump commits include `[skip ci]` | Prevents CI from looping on its own commits |
| Harbor is HTTP, not HTTPS | Both host Docker (`insecure-registries`) and the kind node (`hosts.toml`) must agree |
