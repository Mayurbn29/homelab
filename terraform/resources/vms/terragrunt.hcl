include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../modules/proxmox-vm//."
}

locals {
  environment = lower(get_env("ENV", "homelab"))
  global      = yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))
}

inputs = {
  proxmox_node = local.global.proxmox_node

  vms = {
    # Add VMs here, e.g. cloned from a cloud-init-ready template:
    # tailscale-01 = {
    #   name               = "tailscale-01"
    #   cores              = 2
    #   memory             = 2048
    #   disk_size_gb       = 20
    #   network_bridge     = "vmbr0"
    #   ip_address         = "192.168.1.60/24"
    #   gateway            = local.global.gateway
    #   template_vm_id     = 9000
    #   cloud_init_file_id = "local:snippets/tailscale-01-cloud-init.yaml"
    # }
  }
}
