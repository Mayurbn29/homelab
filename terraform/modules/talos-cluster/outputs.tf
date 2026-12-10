output "talosconfig" {
  description = "Talos client configuration. Sensitive — never commit this; see terraform/README.md for how to pull it out."
  value       = data.talos_client_configuration.this.talos_config
  sensitive   = true
}

output "kubeconfig" {
  description = "Kubeconfig for the new cluster. Sensitive — never commit this; see terraform/README.md for how to pull it out."
  value       = data.talos_cluster_kubeconfig.this.kubeconfig_raw
  sensitive   = true
}

output "node_ips" {
  description = "Map of node name to its static IPv4 address (CIDR)."
  value       = { for k, v in var.nodes : k => v.ip_address }
}

output "kubernetes_client_configuration" {
  description = "Host plus base64-encoded CA/client certificate/client key for the new cluster, in the shape provider blocks (helm, kubernetes) want. Consumed by the argocd-bootstrap stack via a Terragrunt dependency."
  value       = data.talos_cluster_kubeconfig.this.kubernetes_client_configuration
  sensitive   = true
}
