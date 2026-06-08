variable "cluster_name" {
  description = "Name of the kind cluster."
  type        = string
  default     = "platform-local"
}

variable "node_image" {
  description = "kind node image (pin to match your installed kind binary)."
  type        = string
  default     = "kindest/node:v1.31.4"
}

variable "worker_count" {
  description = "Number of worker nodes. MUST be 0 for the local Harbor pull path to work."
  type        = number
  default     = 0
}

variable "certs_dir_host_path" {
  description = "Host path to the containerd certs.d directory, mounted into the node."
  type        = string
  default     = "./kind/certs.d"
}
