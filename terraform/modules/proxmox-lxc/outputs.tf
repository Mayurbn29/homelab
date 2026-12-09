output "container_ids" {
  description = "Map of container name to Proxmox VMID."
  value       = { for k, v in proxmox_virtual_environment_container.this : k => v.vm_id }
}

output "container_ips" {
  description = "Map of container name to its configured IPv4 address (CIDR)."
  value       = { for k, v in var.containers : k => v.ip_address }
}
