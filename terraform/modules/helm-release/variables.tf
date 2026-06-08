variable "release_name" {
  description = "Helm release name."
  type        = string
}

variable "namespace" {
  description = "Target namespace (created if missing)."
  type        = string
}

variable "chart_repository" {
  description = "Helm chart repository URL."
  type        = string
}

variable "chart_name" {
  description = "Chart name within the repository."
  type        = string
}

variable "chart_version" {
  description = "Exact chart version (pin for reproducibility)."
  type        = string
}

variable "values_yaml" {
  description = "List of rendered values YAML documents (later entries win)."
  type        = list(string)
  default     = []
}

variable "wait" {
  description = "Wait for the release to become ready."
  type        = bool
  default     = true
}

variable "timeout" {
  description = "Helm operation timeout in seconds (bump for Harbor)."
  type        = number
  default     = 600
}
