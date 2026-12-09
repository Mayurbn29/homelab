resource "proxmox_virtual_environment_vm" "this" {
  for_each = var.vms

  node_name = var.proxmox_node
  name      = each.value.name
  tags      = each.value.tags

  clone {
    vm_id = each.value.template_vm_id
    full  = true
  }

  cpu {
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    datastore_id = each.value.datastore_id
    interface    = "scsi0"
    size         = each.value.disk_size_gb
  }

  network_device {
    bridge = each.value.network_bridge
  }

  initialization {
    ip_config {
      ipv4 {
        address = each.value.ip_address
        gateway = each.value.gateway
      }
    }

    user_data_file_id = each.value.cloud_init_file_id
  }
}
