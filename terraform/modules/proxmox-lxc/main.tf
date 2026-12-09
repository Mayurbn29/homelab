resource "proxmox_virtual_environment_container" "this" {
  for_each = var.containers

  node_name    = var.proxmox_node
  unprivileged = each.value.unprivileged
  tags         = each.value.tags
  started      = true

  initialization {
    hostname = each.value.hostname

    ip_config {
      ipv4 {
        address = each.value.ip_address
        gateway = each.value.gateway
      }
    }
  }

  cpu {
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    datastore_id = each.value.datastore_id
    size         = each.value.disk_size_gb
  }

  operating_system {
    template_file_id = each.value.ostemplate
    type              = "debian"
  }

  network_interface {
    name = "eth0"
  }
}
