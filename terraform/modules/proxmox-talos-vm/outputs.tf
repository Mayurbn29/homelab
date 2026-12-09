output "vm_ids" {
  description = "Map of node name to Proxmox VMID."
  value       = { for k, v in proxmox_virtual_environment_vm.this : k => v.vm_id }
}

output "node_ips" {
  description = "Map of node name to its static IPv4 address (CIDR)."
  value       = { for k, v in var.nodes : k => v.ip_address }
}
