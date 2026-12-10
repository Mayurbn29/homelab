terraform {
  required_version = ">= 1.7"

  required_providers {
    talos = {
      source  = "siderolabs/talos"
      version = "~> 0.12.0" # built on the Talos 1.14 SDK; 0.13 targets Talos 1.15
    }
  }
}
