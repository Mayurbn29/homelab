# 🏠 Homelab

This repo documents my homelab: the infrastructure code, the self-hosted apps, and the reasoning behind how it's put together.

## Why

As a platform engineer, I work with infrastructure, automation, and Kubernetes professionally. This homelab is where I get to experiment without a change-review process — try new tools, self-host things I actually use, and feel the full weight of running them end to end: backups, security, upgrades, the works.

## Architecture

Everything runs on a single **Proxmox** host today, provisioned with **Terraform + Terragrunt** rather than clicked together in the UI — see [`terraform/`](terraform/) for how that's structured. State lives in **Azure Blob** storage, independent of the homelab hardware itself.

| Workload type | Where | Why |
| --- | --- | --- |
| Lightweight standalone services | LXC containers | Cheaper than a VM, good enough isolation for most self-hosted apps |
| Non-cluster workloads needing a full kernel | VMs | Tailscale-connected hosts today |
| Kubernetes cluster nodes | VMs running **Talos Linux** | Immutable, API-managed OS purpose-built for running Kubernetes — no SSH, no config drift |

**The plan:** move from standalone LXC/VM workloads to a **Talos Kubernetes cluster on Proxmox VMs**, deployed via GitOps rather than `kubectl apply`.

## Self-Hosted Apps

| App | Description | Status |
| --- | --- | --- |
| [Homepage](https://gethomepage.dev/) | Dashboard for everything else in the homelab | ✅ Running (docker-compose today; a [Helm chart](helm/charts/homepage/) is drafted for the move to Kubernetes) |

More to come — see [`helm/`](helm/). The plan is to build a Helm chart for most popular self-hosted apps as they get added here, general enough to eventually live in their own public chart repo.

## Infrastructure & Tooling

| Tool | Used for |
| --- | --- |
| [Terraform](https://www.terraform.io/) + [Terragrunt](https://terragrunt.gruntwork.io/) | Declaratively provisioning Proxmox LXC containers & VMs |
| [bpg/proxmox](https://registry.terraform.io/providers/bpg/proxmox) | Terraform provider for Proxmox |
| [Talos Linux](https://www.talos.dev/) + [siderolabs/talos](https://registry.terraform.io/providers/siderolabs/talos) | OS and Terraform provider for the Kubernetes cluster nodes |
| Azure Blob Storage | Terraform remote state |
| [Helm](https://helm.sh/) | Packaging self-hosted apps for the future Kubernetes cluster |
| [Tailscale](https://tailscale.com/) | Secure access into the homelab, including from GitHub Actions runners |
| GitHub Actions | On-demand (not continuous) infra changes — see [`.github/workflows/`](.github/workflows/) |
| FluxCD / ArgoCD *(planned)* | GitOps delivery once the Kubernetes cluster exists |

## Secrets

Nothing lives in this repo in plaintext. Proxmox, Azure, and Tailscale credentials are supplied via environment variables locally, or via GitHub Actions secrets scoped to a `homelab` Environment in CI — which can optionally require manual approval before anything applies.

## Repo Structure

```
.
├── terraform/     # Terraform modules + Terragrunt stacks for Proxmox infra
│                  # (state in Azure Blob — see terraform/README.md)
├── helm/          # Helm charts for self-hosted apps, plus values for third-party charts
├── homepage/      # gethomepage/homepage dashboard config (docker-compose today)
└── .github/       # CI: on-demand Terraform/Terragrunt runs via GitHub Actions
```

## Roadmap

- [ ] Talos Kubernetes cluster on Proxmox VMs
- [ ] GitOps delivery via FluxCD or ArgoCD
- [ ] Ingress & load balancing
- [ ] Centralized logging & monitoring
- [ ] Broader Tailscale-based access to homelab services
- [ ] Service mesh & advanced networking
- [ ] Helm charts for more self-hosted apps, eventually split into their own repo

Stay tuned for updates. 🚀
