variable "proxmox_node" {
  description = "Name of the Proxmox node to create containers on."
  type        = string
}

variable "containers" {
  description = "Map of LXC containers to create, keyed by a short name."
  type = map(object({
    hostname     = string
    cores        = number
    memory       = number
    disk_size_gb = number
    ip_address   = string # CIDR, e.g. "192.168.1.50/24"
    gateway      = string
    ostemplate   = string # e.g. "local:vztmpl/debian-12-standard_12.7-1_amd64.tar.zst"
    datastore_id = optional(string, "local-lvm")
    unprivileged = optional(bool, true)
    tags         = optional(list(string), [])
  }))
  default = {}
}
