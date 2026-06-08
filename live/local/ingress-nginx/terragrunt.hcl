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

inputs = {
  cluster_endpoint   = dependency.cluster.outputs.endpoint
  cluster_ca         = dependency.cluster.outputs.cluster_ca_certificate
  client_certificate = dependency.cluster.outputs.client_certificate
  client_key         = dependency.cluster.outputs.client_key

  release_name     = "ingress-nginx"
  namespace        = "ingress-nginx"
  chart_repository = "https://kubernetes.github.io/ingress-nginx"
  chart_name       = "ingress-nginx"
  chart_version    = "4.14.3"
  wait             = true
  timeout          = 300

  values_yaml = [file("${get_terragrunt_dir()}/../../../platform/ingress-nginx/values.yaml")]
}
