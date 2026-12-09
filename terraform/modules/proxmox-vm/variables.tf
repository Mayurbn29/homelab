variable "proxmox_node" {
  description = "Name of the Proxmox node to create VMs on."
  type        = string
}

variable "vms" {
  description = "Map of VMs to create (by cloning a template), keyed by a short name."
  type = map(object({
    name               = string
    cores              = number
    memory             = number
    disk_size_gb       = number
    network_bridge     = string
    ip_address         = string # CIDR
    gateway            = string
    template_vm_id     = number # VMID of the template to clone
    datastore_id       = optional(string, "local-lvm")
    cloud_init_file_id = optional(string)
    tags               = optional(list(string), [])
  }))
  default = {}
}
