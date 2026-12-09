# 2026-12-09 — Project planning

**Post:** #0 (why + the plan)

## Goal

Agree on the overall plan: what the project is, how it's phased, which tools, and how to blog it while doing it.

## Starting point

- One Proxmox host. Apps run standalone today: Jellyfin, Sonarr, Radarr, Readarr, Bazarr, Prowlarr, Jackett, Jellyseerr, qBittorrent, Calibre-Web, Nextcloud, Vaultwarden, Grafana, InfluxDB, Kasm, Cockpit fileserver, Homepage (docker-compose).
- Repo already had (uncommitted): Terraform modules + Terragrunt stacks for LXC, VMs and a Talos cluster; Azure Blob state; an on-demand GitHub Actions workflow tunnelling in over Tailscale; a draft Homepage Helm chart and a chart `_template`.
- Nothing has been planned or applied against the real Proxmox host yet.

## What was done

- Settled the two phases:
  1. Talos cluster on Proxmox, provisioned with Terraform, applied from GitHub Actions.
  2. Self-authored Helm charts for the apps, deployed onto the cluster.
- Created branch `phase-1/talos-cluster`, committed the existing work (`1b5d8c3`).
- Added a "Project plan & status" section to `CLAUDE.md` as the hand-off between sessions.
- Scaffolded this `journal/` and the `/journal` skill.

## Decisions and why

- **Talos Linux** (made earlier): immutable, API-managed, no SSH, no drift. Fits the "everything declarative" approach.
- **Argo CD, not Flux.** Apps get created **by hand in the Argo UI**, each pointing at a Helm chart in this repo. No app-of-apps, no ApplicationSet. Values files stay in the repo, so chart/values changes are still Git-driven; only the list of apps lives in the cluster. Terraform installs Argo CD and nothing else.
- **Bitnami-style charts:** a `common` Helm 3 library chart plus one thin chart per app with opinionated defaults (image, port, config path, probes). Rejected: one generic chart like bjw-s `app-template`, because there the user writes everything and the chart adds no app knowledge.
- **Azure login from CI via OIDC**, not a client secret. Not required (the client secret works), but it means no long-lived secret in GitHub and no expiry that breaks CI two years from now. Proxmox token and SSH key stay static secrets: Proxmox has no OIDC trust for GitHub.
- **Secrets in-cluster:** External Secrets backed by Azure Key Vault (preferred). SOPS needs a plugin under Argo.
- **Not migrating:** Proxmox and Cockpit (host-level), Kasm (poor k8s fit), Jackett (redundant with Prowlarr).

## Research notes (verified against the GitHub API today)

- `k8s-at-home/library-charts`: archived, described as "⚠️ Deprecated", last push 2022-08-11. The original inspiration, but dead.
- `bjw-s-labs/helm-charts`: active. Has `charts/library/common` (library chart) and `charts/other/app-template`. Old `bjw-s/helm-charts` URL redirects here. Reference model for my own `common`.
- `whazor/k8s-at-home-search` (kubesearch.dev): README says Flux HelmReleases only, but the code also scans Flux HelmRepository/OCIRepository and **Argo CD Applications**. Indexes public repos tagged `k8s-at-home` or `kubesearch`. Useful to see real-world values per app, and tagging my repo gets it indexed.
- Gotcha I'd have missed: app-template ≠ Flux. A chart doesn't care what deploys it; the Flux skew is a community-history thing.

## Gotchas to watch for (predicted, not hit yet)

- Tailscale subnet router has to cover the **Talos API (:50000) and k8s API (:6443)**, not just Proxmox (:8006/:22). Otherwise the `siderolabs/talos` provider times out from CI.
- Factory schematic extensions are baked in. Decide on Longhorn (`iscsi-tools`, `util-linux-tools`) before first apply.
- CNI is in the machine config. Decide Flannel vs Cilium before first apply.
- `talos_version` 1.9.1 / k8s 1.32 in config are old. Bump before applying.
- Argo renders Helm with `helm template`, so `helm list` shows nothing on the cluster.

## Open questions

- Blog hosting platform?
- CNI: Flannel or Cilium?
- Longhorn, NFS CSI, or both?

## Blog-worthy

- Why Bitnami-style per-app charts and not one generic chart. Also, Broadcom moving Bitnami behind a paid tier in 2025 (from memory, verify before writing) is a timely hook.
- "Why OIDC when a client secret works": short and useful.
- Choosing Argo with UI-created apps over full app-of-apps GitOps: an honest trade-off post, since most homelab guides push the opposite.
