include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "helm" {
  path = "${get_terragrunt_dir()}/../_helm_provider.hcl"
}

terraform {
  source = "${get_terragrunt_dir()}/../../../terraform/modules/helm-release"
}

dependency "cluster" {
  config_path = "../cluster"

  mock_outputs = {
    endpoint               = "https://localhost"
    cluster_ca_certificate = ""
    client_certificate     = ""
    client_key             = ""
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

# Ordering only: nginx IngressClass must exist before the ArgoCD UI Ingress.
dependency "ingress_nginx" {
  config_path = "../ingress-nginx"

  mock_outputs                            = { release_name = "ingress-nginx" }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

inputs = {
  cluster_endpoint   = dependency.cluster.outputs.endpoint
  cluster_ca         = dependency.cluster.outputs.cluster_ca_certificate
  client_certificate = dependency.cluster.outputs.client_certificate
  client_key         = dependency.cluster.outputs.client_key

  release_name     = "argocd"
  namespace        = "argocd"
  chart_repository = "https://argoproj.github.io/argo-helm"
  chart_name       = "argo-cd"
  chart_version    = "9.5.20"
  wait             = true
  timeout          = 600

  values_yaml = [file("${get_terragrunt_dir()}/../../../platform/argocd/values.yaml")]
}
