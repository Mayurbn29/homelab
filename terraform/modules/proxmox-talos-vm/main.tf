# Talos ships as a ready-to-boot disk image rather than something you
# install via cloud-init, so this downloads it once and every VM below
# imports it directly as its boot disk.
#
# Downloaded as an uncompressed qcow2 into the datastore's `import` content
# type so the VMs can use `import_from`, which imports through the Proxmox
# API. The legacy `file_id` path (compressed .raw.zst as `iso`) imports with
# `qm disk import` over SSH and needs root-equivalent sudo on the node.
# Requires `Import` enabled on the datastore (Datacenter > Storage > <id> >
# Content) — it's off by default.
resource "proxmox_virtual_environment_download_file" "talos_image" {
  content_type = "import"
  datastore_id = var.image_datastore_id
  node_name    = var.proxmox_node
  url          = "https://factory.talos.dev/image/${var.schematic_id}/v${var.talos_version}/nocloud-amd64.qcow2"
  file_name    = "talos-v${var.talos_version}-nocloud-amd64.qcow2"
  overwrite    = false
}

resource "proxmox_virtual_environment_vm" "this" {
  for_each = var.nodes

  node_name       = var.proxmox_node
  name            = each.value.name
  tags            = concat([each.value.role], each.value.tags)
  on_boot         = true
  stop_on_destroy = true

  cpu {
    cores = each.value.cores
    type  = var.cpu_type
  }

  memory {
    dedicated = each.value.memory
    floating  = each.value.memory # no ballooning — fixed memory for a k8s node
  }

  disk {
    datastore_id = each.value.datastore_id
    interface    = "virtio0"
    iothread     = true
    discard      = "on"
    size         = each.value.disk_size_gb
    import_from  = proxmox_virtual_environment_download_file.talos_image.id
  }

  network_device {
    bridge = each.value.network_bridge
  }

  # The nocloud Talos image reads its initial network config from this same
  # cloud-init-style mechanism Proxmox uses for template clones, even though
  # Talos itself has no cloud-init agent — Talos's "nocloud" platform variant
  # understands this datasource directly.
  initialization {
    datastore_id = each.value.datastore_id

    ip_config {
      ipv4 {
        address = each.value.ip_address
        gateway = each.value.gateway
      }
    }
  }

  # Requires the qemu-guest-agent Talos system extension to be part of
  # var.schematic_id.
  agent {
    enabled = true
  }

  operating_system {
    type = "l26"
  }
}
