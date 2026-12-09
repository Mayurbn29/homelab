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
