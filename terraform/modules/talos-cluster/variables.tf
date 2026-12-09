variable "proxmox_node" {
  description = "Name of the Proxmox node to create the Talos VMs on."
  type        = string
}

variable "schematic_id" {
  description = "Image Factory (https://factory.talos.dev) schematic ID — see proxmox-talos-vm's schematic_id. The install image patch below is built from this same ID, so nodes always reinstall themselves with the right extensions on upgrade."
  type        = string
}

variable "cpu_type" {
  description = "Proxmox CPU type for the VMs — see proxmox-talos-vm's cpu_type."
  type        = string
  default     = "x86-64-v2-AES"
}

variable "cluster_name" {
  description = "Talos/Kubernetes cluster name."
  type        = string
}

variable "cluster_endpoint" {
  description = "Talos API endpoint for the cluster, e.g. https://192.168.1.70:6443 — a single control-plane node's IP is fine without a VIP; point this at control_plane_vip instead if that's set."
  type        = string
}

variable "control_plane_vip" {
  description = "Optional shared IP floated across control-plane nodes for HA. Leave null with a single control-plane node."
  type        = string
  default     = null
}

variable "talos_version" {
  description = "Talos version to target, e.g. 1.9.1 (no leading v)."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version to install, e.g. 1.32.0 (no leading v)."
  type        = string
}

variable "install_disk" {
  description = "Disk device Talos should install itself to inside each VM. /dev/vda matches the virtio0 disk interface proxmox-talos-vm uses."
  type        = string
  default     = "/dev/vda"
}

variable "nameservers" {
  description = "Optional nameservers to push into every node's machine config. Defaults to whatever the network otherwise provides."
  type        = list(string)
  default     = []
}

variable "allow_scheduling_on_control_planes" {
  description = "Whether regular workloads can be scheduled onto control-plane nodes — worth leaving true on a small homelab cluster so the control-plane node's resources aren't idle."
  type        = bool
  default     = true
}

variable "nodes" {
  description = "Map of cluster nodes, keyed by a short name."
  type = map(object({
    role           = string # "controlplane" or "worker"
    cores          = number
    memory         = number
    disk_size_gb   = number
    network_bridge = string
    ip_address     = string # CIDR, e.g. "192.168.1.70/24"
    gateway        = string
  }))
}
