# homepage

Helm chart for [gethomepage/homepage](https://github.com/gethomepage/homepage),
mirroring the existing [`homepage/compose.yaml`](../../../homepage/compose.yaml)
deployment for use once workloads move to Kubernetes.

## Config

The container's `/app/config` is rendered from a ConfigMap built out of every
file in this chart's `files/` directory (`templates/configmap.yaml` globs
`files/*`). Before installing, copy your config in:

```bash
cp ../../../homepage/config/*.yaml files/
cp ../../../homepage/config/custom.css ../../../homepage/config/custom.js files/
# skip homepage/config/logs/ — that's runtime output, not config
```

`/app/public/images` and `/app/public/icons` (assets uploaded through the UI)
are backed by a PersistentVolumeClaim instead (`values.yaml: persistence`).

## Install

```bash
helm install homepage . -f values.yaml
```
