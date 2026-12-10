output "namespace" {
  description = "Namespace Argo CD runs in."
  value       = helm_release.argocd.namespace
}

output "app_version" {
  description = "Argo CD version deployed by the chart."
  value       = helm_release.argocd.metadata.app_version
}
