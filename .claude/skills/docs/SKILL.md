---
name: docs
description: Write or update pages of the homelab docs site (docs/ + mkdocs.yml) from the actual code and config, or check which pages have drifted from the code. Use when the user runs /docs <component|check>, asks to document part of the setup, or after a config change that the docs habit in CLAUDE.md says must be documented.
---

# /docs <component | check>

The docs site documents **how the homelab is set up right now** and how to operate it. It isn't the blog (the story of how it got here) or the journal (raw notes). Every page is derived from the repo as it is, not from memory or from the conversation.

## Precondition

`docs/` and `mkdocs.yml` must exist (Docs track step D1 in `CLAUDE.md`). If they don't, stop. Say D1 hasn't been done (and D0, the build tool choice, if that's still open) and offer to do it.

## Modes

- **`/docs <component>`**: write or update the page(s) for one component, e.g. `/docs talos`, `/docs argocd`, `/docs ci`, `/docs sonarr`. Use the map below to find the source files and the page path.
- **`/docs check`** (or no argument): find drift. Compare what changed in code since each page was last touched (`git log -1 --format=%H -- <page>`, then `git diff <that>..HEAD -- <source files>`), and list the pages that are out of date with a one-line reason each. Offer to update them; don't update without a yes.

## Where things go

| Component | Source of truth | Page |
|---|---|---|
| Overview | `README.md`, `CLAUDE.md` decisions | `docs/index.md` |
| Bootstrap runbook | everything outside the repo (Azure, Proxmox, Tailscale, Talos Factory, GitHub) | `docs/getting-started/bootstrap.md` |
| Proxmox | `terraform/config/<env>.yaml`, `modules/proxmox-*`, `resources/{lxc-containers,vms}` | `docs/infrastructure/proxmox.md` |
| Terraform/Terragrunt layout | `terraform/resources/terragrunt.hcl`, stack layout, `config/` | `docs/infrastructure/terraform.md` |
| Talos cluster | `modules/talos-cluster`, `modules/proxmox-talos-vm`, `resources/talos-cluster`, `talos:` in config | `docs/infrastructure/talos.md` |
| CI | `.github/workflows/*`, OIDC/Tailscale setup | `docs/infrastructure/ci.md` |
| Argo CD | `modules/argocd-bootstrap`, `resources/argocd-bootstrap`, `helm/values/argo-cd.yaml` | `docs/platform/argocd.md` |
| Platform add-ons | `helm/values/<addon>.yaml` | `docs/platform/<addon>.md` (storage, ingress, cert-manager, secrets) |
| An app | `helm/charts/apps/<app>/`, `helm/values/<app>.yaml` | `docs/apps/<app>.md` |
| Charts | `helm/charts/library/common`, per-chart helm-docs README | `docs/charts/index.md`, `docs/charts/common.md`, `docs/charts/<chart>.md` |
| Operations | upgrade paths, backup/restore, known failures | `docs/operations/{upgrades,backups,troubleshooting}.md` |
| A decision | `CLAUDE.md` "Decisions made", journal "Decisions and why" | `docs/decisions/NNNN-<slug>.md` |

If a component isn't in this table, propose a path that fits the nav, and add the row here in the same change.

## Writing a page

1. **Read the source files first.** Every setting, version, port, path and command on the page must be something you just read in the repo, or something you checked this session (for things outside the repo). Never fill gaps from memory: mark them `<!-- TODO: verify -->` and list them in your report.
2. **Use the template below.** Skip sections that would be empty.
3. **Link to code, don't paste large chunks.** Link files as `https://github.com/Mayurbn29/homelab/blob/main/<path>`. Short snippets (a few lines of config, a command) are fine inline.
4. **No secrets, ever.** Use placeholders (`<proxmox-ip>`, `<api-token>`). Private LAN IPs from `config/*.yaml` are fine. Tokens, keys and passwords are not.
5. **Mark manual steps.** Anything configured by hand outside the repo (Tailscale console, Proxmox storage settings, Argo UI apps) gets an admonition, `!!! note "Manual"`, since the repo can't show it.
6. **Cross-link.** Link the related decision page, and the blog post if `journal/SERIES.md` shows it as published.
7. **Update `mkdocs.yml` nav** if you added a page.
8. **Build-check** with whichever tool `CLAUDE.md` records for D0 (`zensical build` or `mkdocs build --strict`). Fix broken links or nav errors before reporting. If the tool isn't installed, say so; don't skip silently.
9. **Report**: pages written or changed, any TODO-verify items, and the build result. Don't commit, and don't touch `CLAUDE.md` status unless a Docs-track step was completed.

## Page template

```markdown
# <Component>

<One or two sentences: what this is and what it's for in the homelab.>

## How it's set up

<What exists and how it fits together. A small diagram if it helps.>

| Setting | Value | Where |
|---|---|---|
| <e.g. Talos version> | <1.14.8> | [`terraform/config/homelab.yaml`](<link>) |

## Changing it

<Which file to edit, and how the change gets applied: which stack, which workflow, or the Argo UI.>

## Operating it

<Day-to-day commands: access, status checks, logs.>

## Troubleshooting

<Known failure → cause → fix. Pull from journal "Errors and fixes".>

## Related

- Decision: <link>
- Blog: <link, if published>
```
