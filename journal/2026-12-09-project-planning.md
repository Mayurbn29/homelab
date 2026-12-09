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

## Update 14:11

### What was done

- Added two more skills alongside `/journal`:
  - `/blog-outline <post>`: turns a post's journal entries into a bullet outline at `journal/outlines/<NN>-<slug>.md`, with code links at the post's git tag, a fact-check list and a "dropped from the journal" list.
  - `/new-chart <app>`: written now but only usable in Phase 2. It refuses to run until `helm/charts/library/common` exists.
- Confirmed the skills are tracked in Git (`.claude/skills/` isn't ignored), so any clone of the branch gets them.
- Pushed `phase-1/talos-cluster` to GitHub, after fixing the git login (below).
- Restructured the "Project plan & status" section of `CLAUDE.md` into status tables (decisions, Phase 1 steps with owner and status, Phase 2 steps, where we are). Added a "journal habit" rule: Claude offers `/journal` at the end of a session or after a step or notable fix.
- Commits on the branch: `1b5d8c3` (existing work), `e9f31da` (journal + `/journal`), `993aaac` (`/blog-outline` + `/new-chart`), `9cd6c7a` (CLAUDE.md tables).

### Commands

```bash
git push -u origin phase-1/talos-cluster
# fatal: could not read Username for 'https://github.com': Device not configured

brew install gh
gh auth login        # GitHub.com → HTTPS → authenticate Git → browser

gh auth status
git push -u origin phase-1/talos-cluster
# Everything up-to-date
# branch 'phase-1/talos-cluster' set up to track 'origin/phase-1/talos-cluster'.
```

### Errors and fixes

- **`fatal: could not read Username for 'https://github.com': Device not configured`** on the first push.
  Cause: the HTTPS remote had no stored GitHub credentials, and Claude Code's shell can't show an interactive login prompt. `gh` wasn't installed either.
  Fix: installed the GitHub CLI and ran `gh auth login`, which also sets up git's credential helper. The next push reported "Everything up-to-date", so the branch had apparently already been pushed during the login step. Verified with `git rev-parse HEAD origin/phase-1/talos-cluster`: both `993aaac`.

### Decisions and why

- **Write `/new-chart` now, with a guard,** instead of waiting for Phase 2. It has to match the `common` chart's values interface, which doesn't exist yet. So the skill reads the library's real `values.yaml` and uses `apps/homepage` as the reference, instead of hardcoding a structure that would need rewriting later.
- **Skills don't run automatically.** They run when invoked (`/journal`) or when a request matches a skill's description. Rejected: a Claude Code hook to trigger journalling, because hooks fire on fixed events (every reply, session end), not "this session was worth writing up". That means noisy reminders or empty entries. Went with a CLAUDE.md instruction for Claude to *offer* `/journal` at natural stopping points.
- **The CLAUDE.md tables are the only status tracker.** Extra specifics (OIDC flags, Tailscale ports, paths) sit under the tables as "details", without their own checkboxes, so there's only one list to keep in sync.
- **GitHub CLI over SSH remote:** `gh` also helps later with PRs and checking workflow runs.

### Open questions

- Open a PR now so `main` gets the plan and skills? A session started on `main` sees none of it until merged.

### Blog-worthy

- Small but real: "Using Claude Code skills to keep a build journal for a blog series". Covers how the journal → outline → post flow works and why it's not fully automated. Could be a sidebar in post #0 rather than its own post.
