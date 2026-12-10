variable "proxmox_node" {
  description = "Name of the Proxmox node to create Talos VMs on."
  type        = string
}

variable "schematic_id" {
  description = "Image Factory (https://factory.talos.dev) schematic ID to boot from — must include at least the siderolabs/qemu-guest-agent extension so Proxmox can see the VM's status."
  type        = string
}

variable "talos_version" {
  description = "Talos version to download, e.g. 1.9.1 (no leading v)."
  type        = string
}

variable "image_datastore_id" {
  description = "Proxmox datastore to store the downloaded Talos image on. Must have the `Import` content type enabled (off by default)."
  type        = string
  default     = "local"
}

variable "cpu_type" {
  description = "Proxmox CPU type for the VMs. x86-64-v2-AES is a safe modern baseline; use \"host\" for max performance if you're not migrating these VMs between different physical CPUs."
  type        = string
  default     = "x86-64-v2-AES"
}

variable "nodes" {
  description = "Map of Talos VMs to create, keyed by a short name."
  type = map(object({
    name           = string
    role           = string # "controlplane" or "worker" — used as a tag here; drives machine config in the talos-cluster module
    cores          = number
    memory         = number
    disk_size_gb   = number
    network_bridge = string
    ip_address     = string # CIDR, e.g. "192.168.1.70/24" — set via Proxmox's cloud-init-style `initialization` block, which the nocloud Talos image reads on first boot
    gateway        = string
    datastore_id   = optional(string, "local-lvm")
    tags           = optional(list(string), [])
  }))
  default = {}
}
