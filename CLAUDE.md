# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Personal homelab infrastructure-as-code and configuration for a single Proxmox host. Three independent trees: `terraform/` (Proxmox provisioning), `helm/` (charts for self-hosted apps, targeting a Kubernetes cluster that doesn't exist yet), and `homepage/` (a docker-compose deployment of the `gethomepage/homepage` dashboard, running today). See the root `README.md` for the current state and roadmap.

## Project plan & status

**Keep this section current.** The tables below are the single source of truth for status. When a step is completed, a decision is made, or a skill is added, update them in the same change. This is the hand-off point between sessions.

**Docs habit:** any change to configuration or infrastructure (Terraform, Talos config, workflow, charts, values) updates the matching page under `docs/` in the same commit, once the docs site exists (Docs track, D1). Use `/docs <component>` for that; `/docs check` finds pages that have drifted. Docs describe how things are *now*; history belongs in the journal/blog.

**Journal habit:** when the user signals the end of a working session ("done for today", "wrapping up", "that's it"), or right after a Phase step is completed or a notable error is fixed, offer to run `/journal` before moving on. Context is lost when the session ends, so the entry must be written before that.

### The goal

Stand up a **Talos Kubernetes cluster** on the Proxmox host and move the self-hosted apps onto it with **self-authored Bitnami-style Helm charts**, deployed through **Argo CD**, while blogging the whole build in parallel (style reference: https://www.jonashietala.se/blog/2026/05/22/talos_linux_on_proxmox_with_terraform/).

### Decisions made (don't re-litigate)

| Area | Decision |
|---|---|
| Cluster OS | Talos Linux on Proxmox VMs |
| Provisioning | Terraform + Terragrunt, state in Azure Blob |
| CI | GitHub Actions, run manually, reaching the home network through Tailscale, logging in to Azure with **OIDC** |
| GitOps | **Argo CD**. The user creates each app by hand in the UI, pointing at a chart and values file in this repo. Terraform installs only Argo itself |
| Charts | A `common` library chart plus one thin chart per app (Bitnami-style), modelled on `bjw-s-labs` |
| Secrets in-cluster | External Secrets backed by Azure Key Vault |
| Blog | Raw `journal/` entries → `SERIES.md` outline → git tag per post. The user writes the posts |
| Docs | MkDocs-style site in `docs/` + `mkdocs.yml`, published to GitHub Pages; documents the whole setup and every configuration. Build tool still open (see Docs track) |

Decision details:
- **GitOps:** not Flux. No app-of-apps, no `ApplicationSet`, no hand-written `Application` YAML. UI-created apps reference `helm/charts/apps/<app>` and `helm/values/<app>.yaml` by path, so chart/values changes are still Git-driven; only the list of apps lives in the cluster.
- **Charts:** `common` is a Helm 3 library chart (`type: library`); per-app charts carry opinionated defaults (image, ports, paths, probes). Not a single generic chart. Reference: `bjw-s-labs/helm-charts` (`charts/library/common`); `k8s-at-home/library-charts` is archived (2022). kubesearch.dev (indexes Flux HelmReleases and Argo Applications) is the source for real-world values per app.
- **OIDC:** federated credential for `repo:Mayurbn29/homelab:environment:homelab`, no `ARM_CLIENT_SECRET`. Tailscale uses the same GitHub OIDC token (workload identity federation). The Proxmox API token is the only long-lived secret in GitHub.
- **Secrets:** Sealed Secrets is the fallback; SOPS needs a plugin under Argo.

### Phase 1: Talos cluster through Terraform and CI

| Step | What | Who | Status |
|---|---|---|---|
| 0 | Branch, commit, journal scaffold, skills | Claude | ✅ done and pushed |
| A1 | OIDC in the workflow and Terraform backend | Claude | ✅ done |
| A2 | Bump Talos/k8s versions, add the schematic ID slot | Claude | ✅ done |
| A3 | Allow `talos-cluster` through CI | Claude | ✅ done |
| A4 | `argocd-bootstrap` stack (installs Argo CD only) | Claude | ✅ done |
| A5 | Setup runbook: [terraform/BOOTSTRAP.md](terraform/BOOTSTRAP.md) | Claude | ✅ done |
| B1 | Azure: storage, app registration, OIDC federated credential, role | user | ⬜ |
| B2 | Proxmox: `terraform@pve` user, API token, enable `Import` on `local` | user | ⬜ |
| B3 | Tailscale: subnet router for `192.168.1.0/24`, ACL for `tag:ci`, workload identity federation | user | ⬜ |
| B4 | Talos Factory schematic | user | ⬜ |
| B5 | GitHub `homelab` environment and secrets | user | ⬜ |
| C1–C3 | CI plan, apply cluster, verify, apply Argo CD | together | ⬜ |

The A and B tracks don't depend on each other, so the user can work through B while Claude does A. **Still to decide before the first apply:** the CNI (Flannel or Cilium), and whether Longhorn will be wanted, since that changes the Talos schematic.

Step details:
- **A1:** `permissions: id-token: write` and `ARM_USE_OIDC=true` in the workflow, `ARM_CLIENT_SECRET` removed. `use_oidc` is deliberately *not* set in the root `terragrunt.hcl` backend: the backend reads `ARM_USE_OIDC` from the environment, so local runs keep using `az login`.
- **A2:** Talos 1.14.8 / Kubernetes 1.37.4 (verified against GitHub releases 2026-12-10; Talos 1.14 ships k8s 1.37). `siderolabs/talos` provider pinned to `~> 0.12.0` in both the module and the stack (0.12 is built on the Talos 1.14 SDK; 0.13 targets 1.15). `schematic_id` comes from B4. Follow-up after bring-up: module patches use deprecated-but-supported v1alpha1 fields (`.machine.network.*`, `.cluster.allowSchedulingOnControlPlanes`); migrate to `ResolverConfig` / `Layer2VIPConfig` / `KubeNodeConfig`.
- **A3:** kubeconfig stays in Azure state; fetch locally with `terragrunt output -raw kubeconfig`. Docs updated (CLAUDE.md "Commands", `terraform/README.md`).
- **A4:** `modules/argocd-bootstrap` + `resources/argocd-bootstrap`: one `helm_release` (argo-cd chart 10.20.6 = Argo CD v3.6.4, `hashicorp/helm ~> 3.3`), values from `helm/values/argo-cd.yaml` (Dex off), chart version in `homelab.yaml` under `argocd:`. Terraform owns the Argo install — upgrades are a chart-version bump + re-apply, never a self-managing Argo app. New talos-cluster output `kubernetes_client_configuration` (base64 certs; helm provider decodes).
- **B1:** RG / storage account / container, app registration + federated credential, *Storage Blob Data Contributor* on the storage account.
- **B2:** no SSH user: `proxmox-talos-vm` switched from legacy `file_id` (imports via `qm disk import` over SSH, root-equivalent sudo) to `import_from` (API-only), which needs `Import` enabled on the datastore. No resource in the repo needs SSH, so `PROXMOX_VE_SSH_*` are gone. `PROXMOX_VE_INSECURE` is a GitHub environment *variable* (self-signed cert).
- **B3:** the ACL must let `tag:ci` reach 8006 (Proxmox) **and** 50000 (Talos API) / 6443 (k8s API), or the talos provider times out from CI. CI auth is Tailscale workload identity federation (`tailscale/github-action@v4.4.0`, secrets `TS_OAUTH_CLIENT_ID` + `TS_AUDIENCE`, no OAuth secret) — same GitHub OIDC token as Azure.
- **B4:** `qemu-guest-agent`; add `iscsi-tools` + `util-linux-tools` if Longhorn is wanted.
- **B5:** add required reviewers to the environment.
- **C1–C3:** verify with `talosctl health` and `kubectl get nodes`; after Argo, the UI should be reachable with the repo connected.

### Phase 2: Charts and apps

1. Platform layer from upstream charts: storage, ingress/Gateway API, cert-manager, External Secrets.
2. Turn `_template` into the `common` library and rebuild `homepage` on it.
3. Chart tooling: chart-testing, helm-docs, Renovate, publishing to GHCR.
4. App charts, easiest first: the *arr stack, qBittorrent and Calibre-Web, then Jellyfin (GPU), then Vaultwarden and Nextcloud.
5. Cut each app over from the old host, then split the charts into their own public repo.

**Not migrating:** Proxmox, Cockpit, Kasm and Jackett. Grafana, InfluxDB and Nextcloud use upstream charts.

Details: the library goes to `helm/charts/library/common`, app charts to `helm/charts/apps/<app>`, homelab-specific overrides to `helm/values/<app>.yaml`. *arr stack = Sonarr, Radarr, Readarr, Bazarr, Prowlarr, Jellyseerr. Storage = NFS CSI and/or Longhorn. Semver the library from day one.

### Blog, alongside both phases

- **`/journal`:** run at the end of each session to capture commands, errors, fixes and decisions.
- **`/blog-outline <n>`:** turns a post's journal entries into an outline for the user to write from.
- **`/new-chart <app>`:** Phase 2 only. Scaffolds a chart and says what to enter in the Argo UI.
- **Post status:** 11 posts planned in `journal/SERIES.md`. #0 (why and the plan) has its first journal entry and nothing written yet.

Details: journal entries are `journal/YYYY-MM-DD-<slug>.md` (raw, append-only), screenshots in `journal/assets/`, git tag `blog/NN-slug` per post. Claude captures entries, outlines and fact-checks; it doesn't ghost-write posts.

### Docs, alongside both phases

A reference site for the whole setup: how everything is configured and how to operate it. Different job from the blog: **docs = how it is now** (kept current with the code), **blog = how I got here** (written once, tagged), **journal = raw notes** (feeds the blog). Docs and blog posts link to each other.

| Step | What | Who | Status |
|---|---|---|---|
| D0 | Choose the build tool (see below) | user | ⬜ open |
| D1 | Scaffold `docs/` + `mkdocs.yml` with the nav below; local preview works | Claude | ⬜ |
| D2 | Move long-form docs into the site (`terraform/README.md`, `terraform/BOOTSTRAP.md`, `helm/` READMEs); READMEs shrink to short pointers so there's one copy | Claude | ⬜ |
| D3 | Workflow: build on PRs, deploy to GitHub Pages on push to `main` (repo is public, Pages is free) | Claude | ⬜ |
| D4 | Ongoing: every Phase 1/2 step documents its config (docs habit above) using `/docs`; Phase 2 pulls helm-docs chart READMEs into the site | both | ⬜ |

**Build tool (D0):** Material for MkDocs reaches **end of life on 2027-05-05** (its README, checked 2026-12-12; critical/security fixes only until then), and MkDocs itself hasn't released since 1.6.1 (2024-08). The Material team's successor, **Zensical**, reads an existing `mkdocs.yml` but is early (v0.1.6). Either way the content is plain Markdown + `mkdocs.yml`, so switching later is cheap. Recommendation: Zensical from the start, staying within features both support; fall back to Material if Zensical lacks something.

Planned nav:
- **Home**: overview, architecture diagram, links to the blog series
- **Getting started**: the bootstrap runbook (from `terraform/BOOTSTRAP.md`)
- **Infrastructure**: Proxmox, Terraform/Terragrunt layout, Talos cluster, CI (GitHub Actions, Tailscale, OIDC)
- **Platform**: Argo CD, storage, ingress, cert-manager, secrets
- **Apps**: one page per app (chart, values, storage, access)
- **Charts**: the `common` library and per-chart reference (helm-docs output)
- **Operations**: upgrades (Talos, Kubernetes, Argo CD), backups/restore, troubleshooting
- **Decisions**: why Talos, why Argo with UI-created apps, why Bitnami-style charts, why OIDC (from the decisions table)

### Where we are right now

- **Done:** all of the planning, plus Step 0. Everything is committed on `phase-1/talos-cluster` and pushed to GitHub.
- **Not done:** no infrastructure exists yet, and nothing has been planned or applied against Proxmox.
- **Open:** blog hosting platform, CNI, Longhorn, docs build tool (D0), and whether to open a PR so `main` gets the plan and skills.

**Next:** user works through B1–B5 using [terraform/BOOTSTRAP.md](terraform/BOOTSTRAP.md), then C1–C3 together.

### Skills (`.claude/skills/<name>/SKILL.md`)

Skills don't run on their own: the user invokes them (`/journal`), or Claude invokes one when a request matches its description.

- `/journal`: *available.* Writes the session's journal entry and updates `SERIES.md`; does not commit.
- `/new-chart <app>`: *written, usable from Phase 2.* Refuses to run until `helm/charts/library/common` exists; reads the library's real values interface (and `apps/homepage` as the reference consumer) rather than hardcoding one. Researches the app (upstream docs, image, ports, config path, UID/GID, kubesearch), scaffolds `helm/charts/apps/<app>` on `common` with `values.yaml` + `values.schema.json`, runs `helm lint`/`helm template`/`ct`, generates README via helm-docs. Ends by telling the user what to enter in the Argo UI (repo, path, values file, namespace); it does not create the Argo app.
- `/docs <component | check>`: *written, usable once D1 is done.* Writes or updates docs pages from the actual repo (never from memory), using a component → source files → page map and a fixed page template. Marks manual (outside-repo) steps, keeps secrets out, updates `mkdocs.yml` nav, and build-checks with the D0 tool. `/docs check` lists pages that have drifted from the code since they were last touched. Doesn't commit.
- `/blog-outline <post>`: *available.* Turns a post's journal entries into a bullet outline at `journal/outlines/<NN>-<slug>.md`, with links to the code at the post's git tag, a fact-check list, and a "dropped from the journal" list so nothing silently disappears.

## Commands

### Terraform / Terragrunt (`terraform/`)

There is no `live/`-per-environment nesting — stacks under `terraform/resources/` are environment-agnostic; the environment is selected at runtime via the `ENV` variable (defaults to `homelab`, the only one that exists), which points Terragrunt at `terraform/config/<ENV>.yaml` for every environment-specific value (backend storage account, Proxmox node, IP ranges, templates).

```bash
export ENV=homelab   # optional, it's the default

cd terraform/resources/lxc-containers   # or vms, talos-cluster, argocd-bootstrap
terragrunt plan
terragrunt apply
```

`lxc-containers`, `vms`, and `talos-cluster` have no dependency on each other. `argocd-bootstrap` depends on `talos-cluster` (a `dependency` block reads its `kubernetes_client_configuration` output), so it can only be planned once the cluster exists — its mocks cover `init`/`validate` only. To run every stack in the environment together: `cd terraform/resources && terragrunt run-all plan|apply`.

Requires `PROXMOX_VE_ENDPOINT`, `PROXMOX_VE_API_TOKEN`, `PROXMOX_VE_INSECURE` (Proxmox provider; no SSH — everything goes through the API) and `az login` locally / GitHub OIDC in CI (Azure Blob state backend, `use_azuread_auth`) — never stored in this repo. The `.github/workflows/terraform.yaml` workflow runs the same commands on demand from the Actions tab, tunneling a hosted runner into the homelab's tailnet via `tailscale/github-action` since Proxmox isn't reachable from the public internet. All stacks can be applied via the workflow. `talos-cluster`'s sensitive `kubeconfig`/`talosconfig` outputs persist in Azure state, so after a CI apply fetch them locally with `terragrunt output -raw kubeconfig` / `talosconfig`.

### Helm (`helm/`)

No install/release automation exists yet — charts are applied manually with `helm install`/`helm template`/`helm lint` from within each chart directory. To scaffold a new self-authored chart: `cp -r helm/charts/_template helm/charts/<app-name>`.

## Architecture

### Terraform / Terragrunt layering

- `terraform/modules/` — reusable, provider-level modules with no Terragrunt or environment awareness: `proxmox-lxc`, `proxmox-vm` (template clone, for non-cluster hosts), `proxmox-talos-vm` (downloads a Talos qcow2 into the datastore's `import` content type and creates the boot disk with `import_from` — API-only, no template clone, no SSH; static IP still comes from Proxmox's cloud-init-style `initialization` block, which Talos's nocloud platform variant reads), and `talos-cluster` (composes `proxmox-talos-vm` for the nodes, then uses the `siderolabs/talos` provider to generate/apply machine config, bootstrap, and fetch a kubeconfig). `bpg/proxmox` is pinned to `~> 0.95` everywhere — older versions have a known disk-resize bug against newer Proxmox.
- `terraform/config/<env>.yaml` — the only place environment-specific values live, including the Terraform state backend's own location (`deployment_storage_*` keys) alongside stack inputs. Adding a second environment is a new YAML file here, not a directory restructure.
- `terraform/resources/terragrunt.hcl` (root) — wires up the Azure Blob `remote_state` block and generates the `bpg/proxmox` provider config once; every stack underneath inherits both via `include "root" { path = find_in_parent_folders() }`. Individual stacks never declare the Proxmox provider or backend themselves. Exceptions: `talos-cluster` generates its own `siderolabs/talos` provider locally, since no other stack needs it; `argocd-bootstrap` generates its own `hashicorp/helm` provider (credentials fed from the talos-cluster dependency as module variables) and disables the inherited Proxmox provider by redeclaring `generate "provider_proxmox"` with `disable = true`.
- `terraform/resources/<stack>/terragrunt.hcl` — one flat folder per component (no per-environment nesting). Each reads its config via `yamldecode(file("${get_terragrunt_dir()}/${path_relative_from_include()}/../config/${local.environment}.yaml"))` and points `terraform.source` at a module. Cross-stack references (when needed) use `dependency` blocks, not the plain `dependencies` block — that gives access to `dependency.<name>.outputs.*`, not just apply ordering.

### Helm charts

- `helm/charts/_template/` — the starting point for any new self-authored chart (standard Deployment/Service/Ingress/PVC/`_helpers.tpl` skeleton driven entirely by `values.yaml`).
- `helm/charts/homepage/` — config (`services.yaml`, `settings.yaml`, etc.) is rendered into a ConfigMap via `(.Files.Glob "files/*").AsConfig`, reading from that chart's own `files/` directory rather than the sibling `homepage/config/` at the repo root — see `helm/charts/homepage/README.md` for the copy step required before install. Uploaded assets (`/app/public/images`, `/app/public/icons`) are backed by a PVC instead.
- `helm/values/` — for apps installed from someone else's public chart: just the values override lives here, not a vendored copy of the chart.
- The intent (see root `README.md` roadmap) is to eventually generalize `helm/charts/` into its own public repo once there are enough non-homelab-specific charts; it stays in this repo until then.

### CI

`.github/workflows/terraform.yaml` is `workflow_dispatch`-only (deliberate, not triggered on push). It runs against a `homelab` GitHub Environment holding Tailscale/Azure/Proxmox secrets, which can be configured with required reviewers to gate applies/destroys behind manual approval.
