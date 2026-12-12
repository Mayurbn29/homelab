---
name: new-chart
description: Scaffold a Bitnami-style Helm chart for a self-hosted app on top of the repo's `common` library chart, with researched defaults, schema, lint/test and README, then tell the user what to enter in the Argo CD UI. Use when the user runs /new-chart <app> or asks to create a chart for an app.
---

# /new-chart <app>

Create `helm/charts/apps/<app>/`, a thin chart that depends on the repo's `common` library chart and carries opinionated defaults for one app. Charts are meant to be general-purpose (they'll move to a public chart repo later), so nothing homelab-specific goes in the defaults.

## Precondition: the library must exist

Check for `helm/charts/library/common/Chart.yaml` with `type: library`.

If it's missing, **stop**. Tell the user `/new-chart` is a Phase 2 step that comes after turning `helm/charts/_template` into `common` and rebuilding `homepage` on it (see "Project plan & status" in `CLAUDE.md`), and offer to start that instead. Don't scaffold a standalone chart as a workaround.

## Steps

1. **Learn the library's interface. Don't assume it.** Read `helm/charts/library/common/values.yaml`, its templates (the named `define`s, especially the "render everything" entry point), and `helm/charts/apps/homepage/` as the reference consumer. Mirror homepage's structure exactly.
2. **Research the app.** Every default needs a source:
   - Upstream docs / repo: official image and registry, current stable tag, container port(s), config/data paths, required env vars, health endpoint, whether it can run as non-root, and what UID/GID it uses.
   - kubesearch.dev (`https://kubesearch.dev/`): how others deploy it, meaning common mounts, securityContext, extra ports, gotchas.
   - Prefer images that are maintained and multi-arch. If several images exist (official, linuxserver.io, others), list them and recommend one, saying why.
   - Mark anything you couldn't verify as unverified in your report.
3. **Scaffold** `helm/charts/apps/<app>/`, same files as homepage:
   - `Chart.yaml`: `type: application`; `appVersion` = image tag; `version` starts at `0.1.0`; `dependencies` on `common` (`repository: file://../../library/common` while charts live in this repo).
   - `values.yaml`: only what differs from `common`'s defaults, and every key commented. Persistence for config paths on by default; media/data mounts present but off, since they're user-specific.
   - `values.schema.json`: validates the keys this chart exposes.
   - `templates/`: just the library entry-point include, unless the app truly needs something `common` can't express. If so, say what's missing from `common` rather than quietly working around it.
4. **Validate:**
   - `helm dependency update helm/charts/apps/<app>`
   - `helm lint helm/charts/apps/<app>`
   - `helm template test helm/charts/apps/<app>`, then read the output: ports, mounts, probes, securityContext
   - `ct lint --charts helm/charts/apps/<app>` if chart-testing is installed
   - `helm-docs --chart-search-root helm/charts/apps/<app>` if installed, otherwise write `README.md` by hand in homepage's format
5. **Report back:**
   - Files created; image chosen and why; anything unverified.
   - **What to enter in the Argo CD UI.** Apps are created by hand there; this skill never creates them:
     - Repository: `https://github.com/Mayurbn29/homelab`
     - Revision: the branch the chart is on
     - Path: `helm/charts/apps/<app>`
     - Values file: `helm/values/<app>.yaml` (offer to create it with the user's homelab-specific overrides: ingress host, media mounts, storage class)
     - Destination namespace: suggest one
   - If the docs site exists, write `docs/apps/<app>.md` and `docs/charts/<app>.md` following the `/docs` skill's conventions (template, no secrets, nav update, build check).
   - Remind the user to run `/journal` if this was a session worth blogging.
6. **Don't commit.** Update the Phase 2 checklist in `CLAUDE.md` if the app is listed there.
