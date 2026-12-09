# Outline: Why I'm moving my homelab to Talos + Argo CD (and the plan)

**Post #0** · Journal: [2026-12-09-project-planning](../2026-12-09-project-planning.md) · Code: `9cd6c7a` (no tag yet; create `blog/00-why-and-the-plan` before publishing and swap the links over)

## Hook
- I run ~17 self-hosted apps on one Proxmox box, as standalone containers and docker-compose. It works, but everything is hand-managed and nothing is reproducible.
- I'm a platform engineer by day. This series is me rebuilding my homelab like I would at work: declarative, Git-driven, on Kubernetes. Mistakes included.

## Where I'm starting from
- One Proxmox host. Apps: Jellyfin, Sonarr, Radarr, Readarr, Bazarr, Prowlarr, Jackett, Jellyseerr, qBittorrent, Calibre-Web, Nextcloud, Vaultwarden, Grafana, InfluxDB, Kasm, Cockpit fileserver, Homepage
- Snippet: the Homepage dashboard config as the "inventory": [homepage/config/services.yaml#L5-L170](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/homepage/config/services.yaml#L5-L170). A screenshot of the dashboard would work better than YAML here.
- Snippet: Homepage's own deployment, a docker-compose file: [homepage/compose.yaml](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/homepage/compose.yaml)
- What already exists in the repo: Terraform modules + Terragrunt stacks, Azure Blob state, an on-demand GitHub Actions workflow. Not applied to anything yet.

## Where I'm going
- Target: a Talos Kubernetes cluster on Proxmox VMs → my own Helm charts → deployed through Argo CD
- Snippet: architecture table: [README.md#L9-L19](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/README.md#L9-L19)
- Possible diagram: Proxmox → Talos VMs (Terraform, from GitHub Actions over Tailscale) → Argo CD → app charts from this repo

## Why Talos
- Immutable, API-managed, no SSH, no config drift
- Fits the "everything declarative" approach the Terraform side already uses
- Rejected: kubeadm / k3s / RKE2 (one line each on why not, if you want)
- Snippet: Talos config block: [terraform/config/homelab.yaml#L16-L30](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/terraform/config/homelab.yaml#L16-L30)

## Why Argo CD, and why I click apps together in the UI
- Argo over Flux: the user's choice (add your own reasons, as the journal doesn't record them)
- Honest trade-off: apps are created by hand in the Argo UI, pointing at charts + values files in the repo. No app-of-apps, no ApplicationSet.
  - Kept: chart and values changes are still Git-driven
  - Given up: the app list lives only in the cluster; a rebuild means recreating apps in the UI
- Most homelab guides push full app-of-apps GitOps. Saying why I'm not doing that is the interesting bit.
- Aside: Argo renders Helm with `helm template`, so `helm list` on the cluster shows nothing

## Why I'm writing my own charts (Bitnami-style)
- A `common` Helm 3 library chart + one thin chart per app with opinionated defaults (image, port, config path, probes)
- Rejected: one generic chart (bjw-s `app-template` style), where the user writes everything and the chart knows nothing about the app
- Prior art:
  - `k8s-at-home/library-charts`: the original inspiration, archived in 2022
  - `bjw-s-labs/helm-charts`: active, `charts/library/common` is the model I'm following
  - kubesearch.dev: how real homelabs deploy each app. Indexes Flux *and* Argo, despite what its README says.
- Mini-lesson: "app-template ≠ Flux". A chart doesn't care what deploys it.
- Hook: Broadcom/Bitnami catalog changes, so people are looking for alternatives (see fact-check)
- Snippet: the chart template that becomes the library: [helm/charts/_template/](https://github.com/Mayurbn29/homelab/tree/9cd6c7a/helm/charts/_template)
- Long-term: split the charts into their own public repo

## Smaller decisions (could be a quick list)
- CI logs in to Azure with OIDC, not a client secret: no long-lived secret in GitHub, no expiry breaking CI later. Proxmox token + SSH key stay static (Proxmox has no OIDC trust for GitHub). Full detail goes in post #3.
- Secrets in-cluster: External Secrets + Azure Key Vault
- Not migrating: Proxmox, Cockpit (host-level), Kasm (poor k8s fit), Jackett (redundant with Prowlarr). Grafana, InfluxDB, Nextcloud use upstream charts.

## The plan: two phases
- Phase 1: Talos cluster with Terraform, applied from GitHub Actions, then Argo CD bootstrapped
  - Snippet: the workflow tunnelling in over Tailscale: [.github/workflows/terraform.yaml#L56-L66](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/.github/workflows/terraform.yaml#L56-L66)
- Phase 2: platform layer (storage, ingress, cert-manager, secrets) → library chart → app charts, easiest first → cutover
- Possible visual: the Phase 1 table (my steps vs manual steps) from `CLAUDE.md`

## Sidebar: how I'm documenting this
- Raw journal after every session → `SERIES.md` maps entries to posts → outline → I write the post → git tag per post so links don't rot
- Built as Claude Code skills (`/journal`, `/blog-outline`) committed to the repo
- Deliberately not automated: skills run when asked; a hook would fire on every reply, not when a session is worth writing up
- Snippet: [journal/SERIES.md](https://github.com/Mayurbn29/homelab/blob/9cd6c7a/journal/SERIES.md)

## Wrap-up
- What exists now: the plan, the repo structure, Terraform code that hasn't touched real hardware yet
- What I expect to bite (tease for later posts):
  - Tailscale subnet route must cover the Talos API (:50000) and k8s API (:6443), not just Proxmox
  - Talos Factory extensions are baked in, so I have to decide on Longhorn up front
  - CNI is set in the machine config, so Flannel vs Cilium has to be decided before the first apply
- Next: post #1, laying out Terraform + Terragrunt for a single Proxmox host

## Fact-check before publishing
- Broadcom moved Bitnami's catalog behind a paid tier / "legacy" repo in 2025 (marked "from memory" in the journal)
- The Flux skew in homelab repos is "a community-history thing" (onedr0p's cluster-template / home-ops lineage). From memory, never checked.
- SOPS needs a plugin under Argo CD. From memory.
- Azure client secrets expire at 24 months at most. From memory.
- Talos 1.9.1 / k8s 1.32 called "old": confirm current stable versions at time of writing
- k8s-at-home / bjw-s-labs / kubesearch facts were checked against the GitHub API on 2026-12-09. Recheck if publishing much later.

## Dropped from the journal
- The `git push` credentials error (`could not read Username… Device not configured`) → fixed with `gh auth login`. Tooling noise, not part of this story.
- Commit SHAs and the branch name, which only matter internally
- Skill implementation details (the `/new-chart` guard, CLAUDE.md status tables), too inside-baseball. The sidebar covers the idea.
- Open questions (blog platform, CNI, Longhorn storage). Only CNI/Longhorn appear, as teasers in the wrap-up.
