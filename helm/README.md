# Helm

```
helm/
├── charts/
│   ├── _template/   # copy this to scaffold a new self-authored chart
│   └── <app-name>/  # e.g. homepage — one chart per self-hosted app you author
└── values/
    └── <app-name>/   # values overrides for apps installed from a public chart
```

- **`charts/`** — apps where you write the chart yourself. Copy
  [`charts/_template`](charts/_template) as a starting point:
  `cp -r charts/_template charts/<app-name>`, then fill in `Chart.yaml`,
  `values.yaml`, and templates.
- **`values/`** — apps installed from someone else's public chart (e.g. from
  a Helm repo). See [`values/README.md`](values/README.md).

Once there are several apps, this is also the natural place to introduce
`helmfile` or an ArgoCD/FluxCD `Application` per chart for GitOps-style
deploys — noted as a future goal in the top-level [README](../README.md).
