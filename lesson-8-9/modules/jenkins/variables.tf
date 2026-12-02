variable "cluster_name" {
  description = "Назва Kubernetes-кластера"
  type        = string
}

variable "namespace" {
  description = "Namespace для Jenkins"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Версія Helm-чарта Jenkins"
  type        = string
  default     = "5.8.27"
}

variable "service_account_name" {
  description = "Сервіс-акаунт Jenkins з доступом до ECR через IRSA"
  type        = string
  default     = "jenkins-sa"
}

variable "oidc_provider_arn" {
  description = "ARN OIDC-провайдера EKS"
  type        = string
}

variable "oidc_provider_url" {
  description = "URL OIDC-провайдера EKS"
  type        = string
}

variable "ecr_registry" {
  description = "Адреса ECR-реєстру (<account>.dkr.ecr.<region>.amazonaws.com)"
  type        = string
}

variable "ecr_repository" {
  description = "Назва ECR-репозиторію для образу Django"
  type        = string
}

variable "git_repo_url" {
  description = "Репозиторій із Jenkinsfile"
  type        = string
}

variable "git_branch" {
  description = "Гілка, яку збирає pipeline"
  type        = string
}

variable "github_username" {
  description = "GitHub-логін"
  type        = string
}

variable "github_token" {
  description = "GitHub Personal Access Token"
  type        = string
  sensitive   = true
}
