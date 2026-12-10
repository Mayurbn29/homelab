resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = true

  values = var.values_yaml == "" ? [] : [var.values_yaml]

  # Fail the apply if Argo CD doesn't come up, rather than reporting success
  # on a half-started install.
  wait    = true
  timeout = 600
}
