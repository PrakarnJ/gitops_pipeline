output "release_name" {
  description = "Name of the installed release."
  value       = helm_release.this.name
}

output "namespace" {
  description = "Namespace the release was installed into."
  value       = helm_release.this.namespace
}

output "status" {
  description = "Release status."
  value       = helm_release.this.status
}
