# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Personal homelab infrastructure-as-code and configuration for a single Proxmox host. Three independent trees: `terraform/` (Proxmox provisioning), `helm/` (charts for self-hosted apps, targeting a Kubernetes cluster that doesn't exist yet), and `homepage/` (a docker-compose deployment of the `gethomepage/homepage` dashboard, running today). See the root `README.md` for the current state and roadmap.

## Project plan & status

**Keep this section current.** When a step below is completed, a decision is made, or a skill is added, update the checkbox/text here in the same change — this is the hand-off point between sessions.

The goal: stand up a Talos Kubernetes cluster on Proxmox, then move every app currently self-hosted on the server onto it using self-authored Helm charts — while blogging the whole process in parallel (style reference: https://www.jonashietala.se/blog/2026/05/22/talos_linux_on_proxmox_with_terraform/).

### Decisions (don't re-litigate)

- **Cluster OS:** Talos Linux on Proxmox VMs — not kubeadm/k3s/RKE2.
- **GitOps:** Argo CD — not Flux. Apps are created **by hand in the Argo UI** (user's choice), each pointing at a Helm chart — no app-of-apps, no `ApplicationSet`, no hand-written `Application` YAML. Charts and values files still live in this repo (`helm/charts/apps/<app>`, `helm/values/<app>.yaml`) and the UI-created apps reference them by path, so chart/values changes are still Git-driven; only the list of apps lives in the cluster. Terraform installs Argo CD itself and nothing more.
- **Charts:** Bitnami-style — a `common` Helm 3 library chart (`type: library`) plus one thin chart per app carrying opinionated defaults (image, ports, paths, probes). Not a single generic chart. Reference model: `bjw-s-labs/helm-charts` (`charts/library/common`); `k8s-at-home/library-charts` is archived (2022). kubesearch.dev (indexes Flux HelmReleases and Argo Applications) is the source for real-world values per app.
- **CI auth to Azure:** OIDC federated credential (`repo:Mayurbn29/homelab:environment:homelab`), no `ARM_CLIENT_SECRET`.
- **Secrets in-cluster:** External Secrets backed by Azure Key Vault (preferred) or Sealed Secrets — SOPS needs a plugin under Argo.

### Phase 1 — Talos cluster via Terraform + GitHub Actions

- [x] Step 0: branch `phase-1/talos-cluster`, commit current work, scaffold `journal/`, write `/journal` skill
- [ ] A1: OIDC in workflow (`permissions: id-token: write`, `ARM_USE_OIDC=true`) + `use_oidc = true` in root `terragrunt.hcl` backend
- [ ] A2: bump `talos_version` / `kubernetes_version` in `terraform/config/homelab.yaml` to current stable; fill `schematic_id`
- [ ] A3: allow `talos-cluster` via CI (kubeconfig stays in Azure state; fetch locally with `terragrunt output -raw kubeconfig`)
- [ ] A4: new `terraform/resources/argocd-bootstrap` stack (`dependency` on talos-cluster outputs → `helm_release` Argo CD only), plus workflow option
- [ ] A5: bootstrap runbook for the manual prerequisites in `terraform/README.md`
- [ ] B1 (manual): Azure RG / storage account / container, app registration + federated credential, *Storage Blob Data Contributor*
- [ ] B2 (manual): Proxmox `terraform@pve` user/role/API token + SSH user for `bpg/proxmox` disk imports
- [ ] B3 (manual): Tailscale subnet router on the Proxmox host advertising `192.168.1.0/24`; ACL so `tag:ci` reaches 8006/22/50000/6443; OAuth client
- [ ] B4 (manual): Talos Factory schematic (`qemu-guest-agent`; `iscsi-tools` + `util-linux-tools` if Longhorn is wanted later)
- [ ] B5 (manual): GitHub `homelab` environment + required reviewers + secrets
- [ ] C1–C3: CI plan → apply `talos-cluster` (`talosctl health`, `kubectl get nodes`) → apply `argocd-bootstrap` (Argo UI reachable, repo connected)

Open: CNI choice (Flannel default vs Cilium — decide before first apply, it lives in machine config).

### Phase 2 — Charts + apps on the cluster

- [ ] Platform layer (upstream charts via `helm/values/`): storage (NFS CSI and/or Longhorn), ingress/Gateway API, cert-manager, External Secrets
- [ ] Turn `helm/charts/_template` into `helm/charts/library/common`; rebuild `homepage` as its first consumer under `helm/charts/apps/`
- [ ] Chart tooling: chart-testing (`ct`), helm-docs, Renovate, publish to GHCR (OCI); semver the library
- [ ] App charts, easiest first: Sonarr, Radarr, Readarr, Bazarr, Prowlarr, Jellyseerr, qBittorrent, Calibre-Web → Jellyfin (GPU) → Vaultwarden, Nextcloud (data migration last)
- [ ] Cut over each app from the old host; later split `helm/charts/` into its own public repo

Not migrating: Proxmox, Cockpit fileserver (host-level), Kasm (poor k8s fit), Jackett (redundant with Prowlarr). Grafana/InfluxDB/Nextcloud use upstream charts.

### Blog workflow (runs alongside both phases)

- `journal/YYYY-MM-DD-<slug>.md` — raw, append-only session notes: goal, what was done, exact commands, errors + fixes, decisions + why, open questions, blog-worthy highlights. Screenshots in `journal/assets/`.
- `journal/SERIES.md` — planned post list mapped to journal entries, with status.
- Git tag per post (`blog/NN-slug`) at the milestone it describes, so posts link to the code as it was.
- Posts are written by the user; Claude captures journal entries, outlines, and fact-checks — it doesn't ghost-write posts.
- Blog hosting platform: undecided.

### Skills (`.claude/skills/<name>/SKILL.md`)

- `/journal` — *available.* Writes the session's journal entry and updates `SERIES.md`; does not commit.
- `/new-chart <app>` — *written, usable from Phase 2.* Refuses to run until `helm/charts/library/common` exists; reads the library's real values interface (and `apps/homepage` as the reference consumer) rather than hardcoding one. Researches the app (upstream docs, image, ports, config path, UID/GID, kubesearch), scaffolds `helm/charts/apps/<app>` on `common` with `values.yaml` + `values.schema.json`, runs `helm lint`/`helm template`/`ct`, generates README via helm-docs. Ends by telling the user what to enter in the Argo UI (repo, path, values file, namespace) — it does not create the Argo app.
- `/blog-outline <post>` — *available.* Turns a post's journal entries into a bullet outline at `journal/outlines/<NN>-<slug>.md`, with links to the code at the post's git tag, a fact-check list, and a "dropped from the journal" list so nothing silently disappears.

## Commands

### Terraform / Terragrunt (`terraform/`)

There is no `live/`-per-environment nesting — stacks under `terraform/resources/` are environment-agnostic; the environment is selected at runtime via the `ENV` variable (defaults to `homelab`, the only one that exists), which points Terragrunt at `terraform/config/<ENV>.yaml` for every environment-specific value (backend storage account, Proxmox node, IP ranges, templates).

```bash
export ENV=homelab   # optional, it's the default

cd terraform/resources/lxc-containers   # or vms, or talos-cluster
terragrunt plan
terragrunt apply
```

`lxc-containers`, `vms`, and `talos-cluster` have no dependency on each other. To run every stack in the environment together: `cd terraform/resources && terragrunt run-all plan|apply`.

Requires `PROXMOX_VE_ENDPOINT`, `PROXMOX_VE_API_TOKEN`, `PROXMOX_VE_SSH_USERNAME`, `PROXMOX_VE_SSH_PRIVATE_KEY` (Proxmox provider) and `ARM_*` / `az login` (Azure Blob state backend, `use_azuread_auth`) — never stored in this repo. The `.github/workflows/terraform.yaml` workflow runs the same commands on demand from the Actions tab, tunneling a hosted runner into the homelab's tailnet via `tailscale/github-action` since Proxmox isn't reachable from the public internet. `talos-cluster` outputs a sensitive `kubeconfig`/`talosconfig` that CI has nowhere to put yet — apply that one from a local shell (`terragrunt output -raw kubeconfig`), not via the workflow. (Planned to change in Phase 1 step A3 — see "Project plan & status".)

### Helm (`helm/`)

No install/release automation exists yet — charts are applied manually with `helm install`/`helm template`/`helm lint` from within each chart directory. To scaffold a new self-authored chart: `cp -r helm/charts/_template helm/charts/<app-name>`.

## Architecture

### Terraform / Terragrunt layering

- `terraform/modules/` — reusable, provider-level modules with no Terragrunt or environment awareness: `proxmox-lxc`, `proxmox-vm` (template clone, for non-cluster hosts), `proxmox-talos-vm` (imports a Talos disk image directly as the boot disk — no template clone; static IP still comes from Proxmox's cloud-init-style `initialization` block, which Talos's nocloud platform variant reads), and `talos-cluster` (composes `proxmox-talos-vm` for the nodes, then uses the `siderolabs/talos` provider to generate/apply machine config, bootstrap, and fetch a kubeconfig). `bpg/proxmox` is pinned to `~> 0.95` everywhere — older versions have a known disk-resize bug against newer Proxmox.
- `terraform/config/<env>.yaml` — the only place environment-specific values live, including the Terraform state backend's own location (`deployment_storage_*` keys) alongside stack inputs. Adding a second environment is a new YAML file here, not a directory restructure.
- `terraform/resources/terragrunt.hcl` (root) — wires up the Azure Blob `remote_state` block and generates the `bpg/proxmox` provider config once; every stack underneath inherits both via `include "root" { path = find_in_parent_folders() }`. Individual stacks never declare the Proxmox provider or backend themselves. `talos-cluster` is the one exception: it generates its own `siderolabs/talos` provider locally, since no other stack needs it.
- `terraform/resources/<stack>/terragrunt.hcl` — one flat folder per component (no per-environment nesting). Each reads its config via `yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))` and points `terraform.source` at a module. Cross-stack references (when needed) use `dependency` blocks, not the plain `dependencies` block — that gives access to `dependency.<name>.outputs.*`, not just apply ordering.

### Helm charts

- `helm/charts/_template/` — the starting point for any new self-authored chart (standard Deployment/Service/Ingress/PVC/`_helpers.tpl` skeleton driven entirely by `values.yaml`).
- `helm/charts/homepage/` — config (`services.yaml`, `settings.yaml`, etc.) is rendered into a ConfigMap via `(.Files.Glob "files/*").AsConfig`, reading from that chart's own `files/` directory rather than the sibling `homepage/config/` at the repo root — see `helm/charts/homepage/README.md` for the copy step required before install. Uploaded assets (`/app/public/images`, `/app/public/icons`) are backed by a PVC instead.
- `helm/values/` — for apps installed from someone else's public chart: just the values override lives here, not a vendored copy of the chart.
- The intent (see root `README.md` roadmap) is to eventually generalize `helm/charts/` into its own public repo once there are enough non-homelab-specific charts; it stays in this repo until then.

### CI

`.github/workflows/terraform.yaml` is `workflow_dispatch`-only (deliberate, not triggered on push). It runs against a `homelab` GitHub Environment holding Tailscale/Azure/Proxmox secrets, which can be configured with required reviewers to gate applies/destroys behind manual approval.
