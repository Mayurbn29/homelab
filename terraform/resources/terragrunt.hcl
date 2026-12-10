locals {
  environment = lower(get_env("ENV", "homelab"))
  global      = yamldecode(file("${get_terragrunt_dir()}/../config/${local.environment}.yaml"))
}

# Azure Blob backend, shared by every stack under resources/. Each stack gets
# its own state file, keyed by environment and its path relative to here.
remote_state {
  backend = "azurerm"

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }

  config = {
    resource_group_name  = local.global.deployment_storage_resource_group_name
    storage_account_name = local.global.deployment_storage_account_name
    container_name        = local.global.deployment_storage_container_name
    key                    = "${local.environment}/${path_relative_to_include()}/terraform.tfstate"

    # Auth via `az login` locally, or GitHub OIDC in CI (the workflow sets
    # ARM_USE_OIDC=true + ARM_CLIENT_ID/TENANT_ID/SUBSCRIPTION_ID, which the
    # backend reads from the environment). `use_oidc` is deliberately not
    # set here, so local runs keep using the Azure CLI login. Nothing secret
    # lives in this repo.
    use_azuread_auth = true
  }
}

# Proxmox provider, shared by every stack. Configured entirely through
# PROXMOX_VE_ENDPOINT / PROXMOX_VE_API_TOKEN / PROXMOX_VE_INSECURE
# environment variables so no credentials need to live in Terragrunt inputs.
# No PROXMOX_VE_SSH_*: every resource here goes through the API.
generate "provider_proxmox" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.95"
    }
  }
}

provider "proxmox" {}
EOF
}
