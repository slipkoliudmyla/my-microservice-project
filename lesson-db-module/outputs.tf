# --- S3 + DynamoDB ---
output "s3_bucket_name" {
  description = "Ім'я S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_name
}

output "s3_bucket_url" {
  description = "URL S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_url
}

output "dynamodb_table_name" {
  description = "Ім'я таблиці DynamoDB для блокування стейтів"
  value       = module.s3_backend.dynamodb_table_name
}

# --- VPC ---
output "vpc_id" {
  description = "ID створеної VPC"
  value       = module.vpc.vpc_id
}

output "public_subnets" {
  description = "ID публічних підмереж"
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "ID приватних підмереж"
  value       = module.vpc.private_subnets
}

output "internet_gateway_id" {
  description = "ID Internet Gateway"
  value       = module.vpc.internet_gateway_id
}

output "nat_gateway_id" {
  description = "ID NAT Gateway"
  value       = module.vpc.nat_gateway_id
}

# --- ECR ---
output "ecr_repository_url" {
  description = "URL репозиторію ECR"
  value       = module.ecr.repository_url
}

# --- EKS ---
output "eks_cluster_name" {
  description = "Назва EKS-кластера"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Адреса API-сервера Kubernetes"
  value       = module.eks.cluster_endpoint
}

output "kubeconfig_command" {
  description = "Команда, яка налаштовує kubectl на цей кластер"
  value       = "aws eks update-kubeconfig --region us-west-2 --name ${module.eks.cluster_name}"
}

# --- Jenkins ---
output "jenkins_release" {
  description = "Назва Helm-релізу Jenkins"
  value       = module.jenkins.jenkins_release_name
}

output "jenkins_namespace" {
  description = "Namespace Jenkins"
  value       = module.jenkins.jenkins_namespace
}

output "jenkins_url_command" {
  description = "Команда, що показує публічну адресу Jenkins"
  value       = module.jenkins.jenkins_url_command
}

# --- Argo CD ---
output "argo_cd_server_service" {
  description = "Внутрішня адреса Argo CD"
  value       = module.argo_cd.argo_cd_server_service
}

output "argo_cd_admin_password_command" {
  description = "Команда, що показує початковий пароль admin в Argo CD"
  value       = module.argo_cd.admin_password
}

# --- База даних ---
output "db_endpoint" {
  description = "Адреса бази (для Aurora — writer endpoint)"
  value       = module.rds.endpoint
}

output "db_reader_endpoint" {
  description = "Адреса для читання (лише Aurora)"
  value       = module.rds.reader_endpoint
}

output "db_port" {
  description = "Порт бази"
  value       = module.rds.port
}

output "db_password_secret_arn" {
  description = "ARN секрету з паролем бази в Secrets Manager"
  value       = module.rds.master_password_secret_arn
}
