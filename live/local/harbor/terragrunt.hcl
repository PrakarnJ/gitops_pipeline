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

# Ordering only: the nginx IngressClass must exist before Harbor's Ingress.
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

  release_name     = "harbor"
  namespace        = "harbor"
  chart_repository = "https://helm.goharbor.io"
  chart_name       = "harbor"
  chart_version    = "1.19.1"
  wait             = true
  timeout          = 900 # first-boot DB migrations are slow

  values_yaml = [file("${get_terragrunt_dir()}/../../../platform/harbor/values.yaml")]
}
