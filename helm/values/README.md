# Third-party chart values

For apps you install from an existing public Helm chart (rather than one
authored in [`../charts`](../charts)), keep just the values override here
instead of vendoring the whole chart:

```
helm/values/
└── <app-name>/
    └── values.yaml
```

Record where the chart comes from as a comment at the top of each
`values.yaml`, e.g.:

```yaml
# helm repo add bjw-s https://bjw-s-labs.github.io/helm-charts/
# helm install <app-name> bjw-s/app-template -f values.yaml
```

Install with:

```bash
helm install <app-name> <repo>/<chart> -f helm/values/<app-name>/values.yaml
```
