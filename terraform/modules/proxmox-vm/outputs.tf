output "vm_ids" {
  description = "Map of VM name to Proxmox VMID."
  value       = { for k, v in proxmox_virtual_environment_vm.this : k => v.vm_id }
}

output "vm_ips" {
  description = "Map of VM name to its configured IPv4 address (CIDR)."
  value       = { for k, v in var.vms : k => v.ip_address }
}
