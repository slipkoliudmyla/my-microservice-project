variable "cluster_name" {
  description = "Назва EKS-кластера"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes"
  type        = string
  default     = "1.33"
}

variable "subnet_ids" {
  description = "Підмережі для control plane (публічні + приватні)"
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Підмережі, у яких запускаються робочі ноди"
  type        = list(string)
}

variable "instance_types" {
  description = "Типи EC2-інстансів для нод"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "desired_size" {
  description = "Бажана кількість нод"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Мінімальна кількість нод"
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Максимальна кількість нод"
  type        = number
  default     = 3
}
