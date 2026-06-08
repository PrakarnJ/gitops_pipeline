# Included by every Helm unit (ingress-nginx, harbor, argocd). Generates the
# helm + kubernetes providers configured ENTIRELY from input variables. Those
# variables are populated from dependency.cluster.outputs, so the provider config
# never references a managed resource attribute -- the mechanical fix for the
# "Provider configuration depends on resource attributes" error.
#
# NOTE: uses the hashicorp/helm v3 `kubernetes = { ... }` nested-object syntax.
generate "k8s_helm_provider" {
  path      = "provider_helm.tf"
  if_exists = "overwrite"
  contents  = <<-EOF
    variable "cluster_endpoint" {
      type = string
    }
    variable "cluster_ca" {
      type      = string
      sensitive = true
    }
    variable "client_certificate" {
      type      = string
      sensitive = true
    }
    variable "client_key" {
      type      = string
      sensitive = true
    }

    # tehcyx/kind exports these as raw PEM -- pass them straight through,
    # do NOT base64decode (that would double-decode and break TLS auth).
    provider "helm" {
      kubernetes = {
        host                   = var.cluster_endpoint
        cluster_ca_certificate = var.cluster_ca
        client_certificate     = var.client_certificate
        client_key             = var.client_key
      }
    }

    provider "kubernetes" {
      host                   = var.cluster_endpoint
      cluster_ca_certificate = var.cluster_ca
      client_certificate     = var.client_certificate
      client_key             = var.client_key
    }
  EOF
}
