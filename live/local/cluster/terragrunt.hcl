# The DAG root: creates the kind cluster. No dependency block -- nothing precedes
# it. It only needs the kind provider (which needs no running cluster).

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_terragrunt_dir()}/../../../terraform/modules/kind-cluster"
}

generate "provider" {
  path      = "provider_kind.tf"
  if_exists = "overwrite"
  contents  = <<-EOF
    provider "kind" {}
  EOF
}

inputs = {
  worker_count = 0 # single-node is required; see module variables.tf

  # Absolute host path so the containerd certs.d mount resolves correctly
  # (Terraform runs in a cache dir, so a relative "./kind/certs.d" would break).
  certs_dir_host_path = "${get_terragrunt_dir()}/../../../kind/certs.d"
}
