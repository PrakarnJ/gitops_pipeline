# Root Terragrunt config (named root.hcl, not terragrunt.hcl, per current
# Terragrunt guidance). Every unit includes this for the local state backend and
# shared env inputs. Local backend -- this is a laptop platform; state lives
# per-unit alongside each terragrunt.hcl.

locals {
  env_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
}

remote_state {
  backend = "local"
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    # get_terragrunt_dir() resolves to the CHILD unit's directory when included,
    # so each unit keeps its own terraform.tfstate.
    path = "${get_terragrunt_dir()}/terraform.tfstate"
  }
}

inputs = local.env_vars.inputs
