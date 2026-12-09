include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../modules/proxmox-lxc//."
}

locals {
  environment = lower(get_env("ENV", "homelab"))
  global      = yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))
}

inputs = {
  proxmox_node = local.global.proxmox_node

  containers = {
    # Add containers here as you migrate services off docker-compose, e.g.:
    # homepage = {
    #   hostname     = "homepage"
    #   cores        = 1
    #   memory       = 512
    #   disk_size_gb = 4
    #   ip_address   = "192.168.1.50/24"
    #   gateway      = local.global.gateway
    #   ostemplate   = local.global.lxc_ostemplate
    # }
  }
}
