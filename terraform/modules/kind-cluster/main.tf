# Creates the single-node kind cluster and exports discrete connection attributes
# (endpoint + client cert/key + CA). Downstream Terragrunt units consume those as
# input variables so their helm/kubernetes provider blocks never reference a
# resource attribute -- which is what avoids the classic
# "Provider configuration depends on resource attributes" error.

resource "kind_cluster" "this" {
  name           = var.cluster_name
  node_image     = var.node_image
  wait_for_ready = true # block until API server + nodes are Ready

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"

      kubeadm_config_patches = [
        <<-EOT
        kind: InitConfiguration
        nodeRegistration:
          kubeletExtraArgs:
            node-labels: "ingress-ready=true"
        EOT
      ]

      extra_port_mappings {
        container_port = 80
        host_port      = 80
        protocol       = "TCP"
      }
      extra_port_mappings {
        container_port = 443
        host_port      = 443
        protocol       = "TCP"
      }

      # Mount containerd registry config so the node can pull from local Harbor.
      extra_mounts {
        host_path      = var.certs_dir_host_path
        container_path = "/etc/containerd/certs.d"
      }
    }

    # Workers are intentionally opt-in and default to none. See variables.tf.
    dynamic "node" {
      for_each = range(var.worker_count)
      content {
        role = "worker"
      }
    }
  }
}
