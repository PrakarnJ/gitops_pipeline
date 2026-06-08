output "endpoint" {
  description = "Host-reachable API server endpoint (https://127.0.0.1:<port>)."
  value       = kind_cluster.this.endpoint
}

output "cluster_ca_certificate" {
  description = "Base64-ish PEM CA cert for the API server."
  value       = kind_cluster.this.cluster_ca_certificate
  sensitive   = true
}

output "client_certificate" {
  description = "Client certificate for API auth."
  value       = kind_cluster.this.client_certificate
  sensitive   = true
}

output "client_key" {
  description = "Client key for API auth."
  value       = kind_cluster.this.client_key
  sensitive   = true
}

output "kubeconfig_path" {
  description = "Path to the generated kubeconfig (for human kubectl use)."
  value       = kind_cluster.this.kubeconfig_path
}

output "cluster_name" {
  description = "Name of the created cluster."
  value       = kind_cluster.this.name
}
