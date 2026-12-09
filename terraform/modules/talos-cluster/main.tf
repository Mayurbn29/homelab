locals {
  controlplane_ip = [for node in var.nodes : split("/", node.ip_address)[0] if node.role == "controlplane"][0]
  all_node_ips    = [for node in var.nodes : split("/", node.ip_address)[0]]
}

module "vms" {
  source = "../proxmox-talos-vm"

  proxmox_node  = var.proxmox_node
  schematic_id  = var.schematic_id
  talos_version = var.talos_version
  cpu_type      = var.cpu_type

  nodes = {
    for name, node in var.nodes : name => {
      name           = name
      role           = node.role
      cores          = node.cores
      memory         = node.memory
      disk_size_gb   = node.disk_size_gb
      network_bridge = node.network_bridge
      ip_address     = node.ip_address
      gateway        = node.gateway
    }
  }
}

resource "talos_machine_secrets" "this" {
  talos_version = "v${var.talos_version}"
}

data "talos_client_configuration" "this" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.this.client_configuration
  endpoints            = local.all_node_ips
  nodes                = local.all_node_ips
}

data "talos_machine_configuration" "this" {
  for_each = var.nodes

  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_type       = each.value.role
  machine_secrets    = talos_machine_secrets.this.machine_secrets
  talos_version      = "v${var.talos_version}"
  kubernetes_version = "v${var.kubernetes_version}"

  config_patches = concat(
    [
      yamlencode({
        machine = {
          install = {
            disk  = var.install_disk
            image = "factory.talos.dev/installer/${var.schematic_id}:v${var.talos_version}"
          }
        }
      })
    ],
    length(var.nameservers) > 0 ? [
      yamlencode({
        machine = {
          network = {
            nameservers = var.nameservers
          }
        }
      })
    ] : [],
    each.value.role == "controlplane" ? [
      yamlencode({
        cluster = {
          allowSchedulingOnControlPlanes = var.allow_scheduling_on_control_planes
        }
      })
    ] : [],
    each.value.role == "controlplane" && var.control_plane_vip != null ? [
      yamlencode({
        machine = {
          network = {
            interfaces = [{
              interface = "eth0"
              vip = {
                ip = var.control_plane_vip
              }
            }]
          }
        }
      })
    ] : []
  )
}

resource "talos_machine_configuration_apply" "this" {
  for_each = var.nodes

  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.this[each.key].machine_configuration
  node                        = split("/", each.value.ip_address)[0]

  depends_on = [module.vms]
}

resource "talos_machine_bootstrap" "this" {
  client_configuration = talos_machine_secrets.this.client_configuration
  node                  = local.controlplane_ip
  endpoint              = local.controlplane_ip

  depends_on = [talos_machine_configuration_apply.this]
}

data "talos_cluster_kubeconfig" "this" {
  client_configuration = talos_machine_secrets.this.client_configuration
  node                  = local.controlplane_ip
  endpoint              = local.controlplane_ip

  depends_on = [talos_machine_bootstrap.this]
}
