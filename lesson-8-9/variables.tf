variable "region" {
  description = "Регіон AWS"
  type        = string
  default     = "us-west-2"
}

variable "git_repo_url" {
  description = "Git-репозиторій із Jenkinsfile і Helm-чартом"
  type        = string
  default     = "https://github.com/slipkoliudmyla/my-microservice-project.git"
}

variable "git_branch" {
  description = "Гілка, яку збирає Jenkins і за якою стежить Argo CD"
  type        = string
  default     = "lesson-8-9"
}

variable "github_username" {
  description = "GitHub-логін (для пушу нового тегу в values.yaml)"
  type        = string
}

variable "github_token" {
  description = "GitHub Personal Access Token з правом Contents: Read and write"
  type        = string
  sensitive   = true
}
