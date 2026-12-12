output "endpoint" {
  description = "Адреса для підключення (для Aurora — writer endpoint)"
  value       = var.use_aurora ? aws_rds_cluster.aurora[0].endpoint : aws_db_instance.standard[0].address
}

output "reader_endpoint" {
  description = "Адреса для читання (лише Aurora; для звичайної RDS — null)"
  value       = var.use_aurora ? aws_rds_cluster.aurora[0].reader_endpoint : null
}

output "port" {
  description = "Порт бази"
  value       = local.port
}

output "db_name" {
  description = "Назва бази даних"
  value       = var.db_name
}

output "username" {
  description = "Ім'я головного користувача"
  value       = var.username
}

output "master_password_secret_arn" {
  description = "ARN секрету з паролем у Secrets Manager (якщо пароль генерує AWS)"
  value = local.manage_password ? (
    var.use_aurora ? aws_rds_cluster.aurora[0].master_user_secret[0].secret_arn : aws_db_instance.standard[0].master_user_secret[0].secret_arn
  ) : null
}

output "security_group_id" {
  description = "ID Security Group бази"
  value       = aws_security_group.rds.id
}

output "subnet_group_name" {
  description = "Назва DB Subnet Group"
  value       = aws_db_subnet_group.default.name
}

output "parameter_group_name" {
  description = "Назва Parameter Group (для Aurora — Cluster Parameter Group)"
  value       = var.use_aurora ? aws_rds_cluster_parameter_group.aurora[0].name : aws_db_parameter_group.standard[0].name
}
