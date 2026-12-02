variable "name" {
  description = "Назва Helm-релізу"
  type        = string
  default     = "argo-cd"
}

variable "namespace" {
  description = "Namespace для Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Версія чарта Argo CD"
  type        = string
  default     = "5.46.4"
}

variable "git_repo_url" {
  description = "Git-репозиторій із Helm-чартом застосунку"
  type        = string
}

variable "git_branch" {
  description = "Гілка, за якою стежить Argo CD"
  type        = string
}
