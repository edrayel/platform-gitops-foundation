output "namespace" {
  description = "Managed namespace name."
  value       = kubernetes_namespace_v1.platform.metadata[0].name
}

output "service_account_name" {
  description = "Managed service account name."
  value       = kubernetes_service_account_v1.platform.metadata[0].name
}

output "role_name" {
  description = "Managed role name."
  value       = kubernetes_role_v1.platform_reader.metadata[0].name
}
