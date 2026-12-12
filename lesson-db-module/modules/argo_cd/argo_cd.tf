# ---------- Argo CD (офіційний Helm-чарт) ----------
resource "helm_release" "argo_cd" {
  name             = var.name
  namespace        = var.namespace
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  create_namespace = true

  values = [
    file("${path.module}/values.yaml")
  ]
}

# ---------- Argo CD Applications ----------
# Локальний чарт ./charts створює ресурси Application і Repository:
# Argo CD бачить їх і починає стежити за Helm-чартом django-app у Git.
resource "helm_release" "argo_apps" {
  name             = "${var.name}-apps"
  chart            = "${path.module}/charts"
  namespace        = var.namespace
  create_namespace = false

  # Репозиторій і гілку беремо зі змінних Terraform
  set {
    name  = "gitRepoUrl"
    value = var.git_repo_url
  }
  set {
    name  = "gitBranch"
    value = var.git_branch
  }

  depends_on = [helm_release.argo_cd]
}
