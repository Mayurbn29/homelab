variable "namespace" {
  description = "Namespace Argo CD is installed into (created if missing)."
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Version of the argo-cd chart from https://argoproj.github.io/argo-helm. Upgrading Argo CD means bumping this and re-applying — Terraform owns the install, so don't also manage Argo CD as an app inside itself."
  type        = string
}

variable "values_yaml" {
  description = "Contents of the chart values file (helm/values/argo-cd.yaml)."
  type        = string
  default     = ""
}

# The four kubernetes_* variables aren't used by any resource here — they're
# read by the helm provider block that resources/argocd-bootstrap/terragrunt.hcl
# generates, which is where they come from (the talos-cluster stack's
# kubernetes_client_configuration output). Certificates are base64-encoded,
# exactly as the Talos provider returns them; the generated provider decodes.

variable "kubernetes_host" {
  description = "Kubernetes API endpoint, e.g. https://192.168.1.70:6443."
  type        = string
}

variable "kubernetes_ca_certificate" {
  description = "Base64-encoded cluster CA certificate."
  type        = string
}

variable "kubernetes_client_certificate" {
  description = "Base64-encoded client certificate."
  type        = string
}

variable "kubernetes_client_key" {
  description = "Base64-encoded client key."
  type        = string
  sensitive   = true
}
