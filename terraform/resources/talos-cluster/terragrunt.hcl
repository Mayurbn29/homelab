include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../modules/talos-cluster//."
}

locals {
  environment = lower(get_env("ENV", "homelab"))
  global      = yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))
}

# Unlike the Proxmox provider, siderolabs/talos is only needed by this one
# stack, so it's generated here instead of at the shared root.
generate "provider_talos" {
  path      = "provider_talos.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_providers {
    talos = {
      source  = "siderolabs/talos"
      version = "~> 0.12.0"
    }
  }
}

provider "talos" {}
EOF
}

inputs = {
  proxmox_node = local.global.proxmox_node

  schematic_id       = local.global.talos.schematic_id
  cluster_name       = local.global.talos.cluster_name
  cluster_endpoint   = local.global.talos.cluster_endpoint
  control_plane_vip  = try(local.global.talos.control_plane_vip, null)
  talos_version      = local.global.talos.talos_version
  kubernetes_version = local.global.talos.kubernetes_version
  install_disk       = try(local.global.talos.install_disk, "/dev/vda")
  nameservers        = try(local.global.talos.nameservers, [])
  nodes              = local.global.talos.nodes
}
