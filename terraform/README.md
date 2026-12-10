# Terraform / Terragrunt

Infrastructure-as-code for the Proxmox host this homelab runs on, managed
with Terraform + Terragrunt. State lives in Azure Blob storage rather than
locally or on the Proxmox host itself, so it survives independently of the
homelab hardware.

```
terraform/
├── config/      # one <env>.yaml per environment — backend location + all stack inputs
├── modules/     # reusable modules (proxmox-lxc, proxmox-vm, proxmox-talos-vm, talos-cluster, argocd-bootstrap)
└── resources/   # Terragrunt stacks — one folder per component, env-agnostic
    ├── terragrunt.hcl        # root: azurerm remote state + proxmox provider generation
    ├── lxc-containers/
    ├── vms/
    ├── talos-cluster/
    └── argocd-bootstrap/     # depends on talos-cluster
```

The Proxmox provider (`bpg/proxmox`) and the Azure Blob remote state are
both wired up once, at the root `resources/terragrunt.hcl`, and shared by
every stack underneath it — nothing provider- or backend-related needs
repeating per stack. Provider and Azure auth are never stored in this repo;
both come from the environment at apply time: `PROXMOX_VE_ENDPOINT`,
`PROXMOX_VE_API_TOKEN` (and `PROXMOX_VE_INSECURE` for a self-signed cert),
plus `az login` locally or OIDC in CI. The provider never SSHes into the
node: every resource here goes through the Proxmox API.

**First time?** [BOOTSTRAP.md](BOOTSTRAP.md) is the runbook for everything
that has to exist outside this repo first (Azure, Proxmox token, Tailscale,
Talos schematic, GitHub environment), and the bring-up order.

Stacks themselves don't know which environment they belong to — that's
selected at runtime via the `ENV` variable, which points at a matching
`config/<ENV>.yaml` holding everything environment-specific: the backend
storage account, the target Proxmox node, IP ranges, templates. Right now
there's only `homelab.yaml`, since this is a single Proxmox host, but the
split means a second host or environment is just another YAML file, not a
restructuring.

There are currently four stacks:

- **`lxc-containers`** — lightweight LXC containers on Proxmox, for
  self-hosted services that don't need full VM isolation.
- **`vms`** — full VMs cloned from a cloud-init template, used for anything
  that needs its own kernel but isn't part of the Kubernetes cluster —
  currently, Tailscale-connected hosts (Tailscale installed manually after
  provisioning).
- **`talos-cluster`** — the Kubernetes cluster nodes, running
  [Talos Linux](https://www.talos.dev/). This one's structured differently
  from `vms` because Talos isn't a normal cloud-init'd Linux distro: the
  `proxmox-talos-vm` module downloads a prebuilt Talos qcow2 into the
  datastore's `import` content type and creates each VM's boot disk from it
  with `import_from` (API-only, no template clone, no SSH), and the `talos-cluster`
  module (which composes it) then uses the `siderolabs/talos` provider to
  generate each node's machine config, apply it over the network, bootstrap
  etcd, and hand back a kubeconfig. That provider is generated inside
  `resources/talos-cluster/terragrunt.hcl` itself rather than at the shared
  root, since nothing else here talks to Talos. Talos still reads its
  initial static IP from Proxmox's cloud-init-style `initialization` block
  (its "nocloud" platform variant understands that datasource) — it just
  never gets SSH'd into or cloud-init-scripted the way `vms` does.

  Three things have to exist before this stack can apply:
  - The `Import` content type enabled on the image datastore (`local` by
    default), which Proxmox leaves off. See [BOOTSTRAP.md](BOOTSTRAP.md).
  - A Talos image schematic built at
    [Image Factory](https://factory.talos.dev) with at least the
    `siderolabs/qemu-guest-agent` extension, its ID set as
    `talos.schematic_id` in `config/homelab.yaml`. The module builds both
    the image download URL and the install-image reference from that one
    ID, so an upgrade reinstalls with the same extensions rather than
    reverting to a vanilla image.
  - Each node's static IP assigned in `config/homelab.yaml` — has to be
    known before the machine config is generated and before Terraform can
    reach the node to apply it, not discovered after the fact.

  `talosconfig` and `kubeconfig` come out as sensitive Terraform outputs,
  not files — pull them out explicitly and never commit them:
  ```bash
  cd terraform/resources/talos-cluster
  terragrunt output -raw kubeconfig > ~/.kube/homelab.config
  terragrunt output -raw talosconfig > ~/.talos/homelab.config
  ```
  Applying through the workflow below is fine: CI never needs these files
  itself, and both outputs persist in the Azure state, so the commands above
  work from any shell with `az login` access after a CI apply.

  The machine-config patches in `modules/talos-cluster` still use v1alpha1
  fields Talos has deprecated (`.machine.network.*` since 1.12,
  `.cluster.allowSchedulingOnControlPlanes` since 1.14). They're still
  supported; moving to the multi-document format (`ResolverConfig`,
  `Layer2VIPConfig`, `KubeNodeConfig`) is a follow-up once the cluster is up.

  Modeled after [this writeup](https://www.jonashietala.se/blog/2026/05/22/talos_linux_on_proxmox_with_terraform/)
  of the same setup — worth reading if something here doesn't apply cleanly
  to newer `bpg/proxmox`/`siderolabs/talos` provider versions than the ones
  pinned in these modules. It also flags a real Proxmox/provider version
  compatibility gotcha (disk resize failures on `bpg/proxmox` 0.95.x against
  Proxmox 8.x — fixed on Proxmox 9.1.6) worth checking if `terraform apply`
  fails on disk resize.

- **`argocd-bootstrap`** — installs [Argo CD](https://argo-cd.readthedocs.io/)
  into the Talos cluster with a single `helm_release` (upstream `argo-cd`
  chart; version under `argocd:` in `config/homelab.yaml`, values in
  [`helm/values/argo-cd.yaml`](../helm/values/argo-cd.yaml)). It reads the
  cluster's API endpoint and client certificates from `talos-cluster`'s
  outputs through a Terragrunt `dependency`, so it can only be planned once
  the cluster exists. Terraform owns this install: upgrading Argo CD is a
  chart-version bump and a re-apply. Apps themselves are created by hand in
  the Argo CD UI, not by Terraform.

  Logging in the first time (Dex/SSO is off, so it's the built-in `admin`
  user):
  ```bash
  export KUBECONFIG=~/.kube/homelab.config
  kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath='{.data.password}' | base64 -d; echo
  kubectl -n argocd port-forward svc/argocd-server 8080:443
  # → https://localhost:8080 (self-signed cert), user: admin
  ```
  Change the password after the first login, then delete
  `argocd-initial-admin-secret`.

## CI

[`.github/workflows/terraform.yaml`](../.github/workflows/terraform.yaml)
runs any stack on demand from the Actions tab, rather than on every push —
infra changes here are deliberate, not continuous. Since GitHub's hosted
runners can't reach Proxmox on the home LAN directly, the job joins the
tailnet mid-run (`tailscale/github-action`, workload identity federation, so
no Tailscale secret) before touching Terragrunt. The Proxmox host is a
Tailscale subnet router for the LAN, which is how the runner reaches both
the Proxmox API and the Talos/Kubernetes APIs on the cluster VMs. The job
runs against a `homelab` GitHub Environment, which is where its Tailscale,
Azure, and Proxmox credentials live as secrets, and which can optionally
require manual approval before an apply or destroy goes through.

Azure auth from CI uses OIDC rather than a client secret: the job requests
a GitHub OIDC token (`permissions: id-token: write`) and, with
`ARM_USE_OIDC=true`, the azurerm backend exchanges it for a short-lived
Azure token via a federated credential on the app registration. The only
Azure values stored in GitHub are `ARM_CLIENT_ID`, `ARM_TENANT_ID` and
`ARM_SUBSCRIPTION_ID`, which are identifiers, not credentials.
