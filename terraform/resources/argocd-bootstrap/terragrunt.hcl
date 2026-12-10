include "root" {
  path = find_in_parent_folders()
}

terraform {
  source = "../../modules/argocd-bootstrap//."
}

locals {
  environment = lower(get_env("ENV", "homelab"))
  global      = yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))
}

# The cluster this installs into, and the credentials to reach it, come from
# the talos-cluster stack's outputs. Mocks only cover init/validate: a plan
# needs the real cluster, since the helm provider talks to the API server.
dependency "talos_cluster" {
  config_path = "../talos-cluster"

  mock_outputs = {
    kubernetes_client_configuration = {
      host               = "https://127.0.0.1:6443"
      ca_certificate     = "bW9jaw=="
      client_certificate = "bW9jaw=="
      client_key         = "bW9jaw=="
    }
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate"]
}

# This stack never touches Proxmox, so switch off the provider the root
# config generates for every stack (a child generate block with the same
# name replaces the parent's under Terragrunt's default shallow merge).
generate "provider_proxmox" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  disable   = true
  contents  = ""
}

# Like talos-cluster's talos provider, helm is only needed here, so it's
# generated locally. Its credentials are module variables fed from the
# dependency above; certificates arrive base64-encoded from Talos.
generate "provider_helm" {
  path      = "provider_helm.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "helm" {
  kubernetes = {
    host                   = var.kubernetes_host
    cluster_ca_certificate = base64decode(var.kubernetes_ca_certificate)
    client_certificate     = base64decode(var.kubernetes_client_certificate)
    client_key             = base64decode(var.kubernetes_client_key)
  }
}
EOF
}

inputs = {
  namespace     = try(local.global.argocd.namespace, "argocd")
  chart_version = local.global.argocd.chart_version
  values_yaml   = file("${get_repo_root()}/helm/values/argo-cd.yaml")

  kubernetes_host               = dependency.talos_cluster.outputs.kubernetes_client_configuration.host
  kubernetes_ca_certificate     = dependency.talos_cluster.outputs.kubernetes_client_configuration.ca_certificate
  kubernetes_client_certificate = dependency.talos_cluster.outputs.kubernetes_client_configuration.client_certificate
  kubernetes_client_key         = dependency.talos_cluster.outputs.kubernetes_client_configuration.client_key
}
