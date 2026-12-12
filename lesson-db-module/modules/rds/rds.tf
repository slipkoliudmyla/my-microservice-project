# ---------- Звичайна RDS-база (use_aurora = false) ----------
# count = 0 або 1: ресурс створюється лише тоді, коли Aurora вимкнена.

# Parameter Group з базовими параметрами (max_connections, log_statement, work_mem)
resource "aws_db_parameter_group" "standard" {
  count = var.use_aurora ? 0 : 1

  name        = "${var.name}-rds-params"
  family      = var.parameter_group_family_rds
  description = "Parameter group for ${var.name} (${var.engine})"

  dynamic "parameter" {
    for_each = var.parameters
    content {
      name  = parameter.key
      value = parameter.value
      # pending-reboot підходить і для статичних параметрів (як max_connections), і для динамічних
      apply_method = "pending-reboot"
    }
  }

  tags = var.tags
}

resource "aws_db_instance" "standard" {
  count = var.use_aurora ? 0 : 1

  identifier        = var.name
  engine            = var.engine
  engine_version    = var.engine_version
  instance_class    = var.instance_class
  allocated_storage = var.allocated_storage
  storage_type      = "gp3"

  db_name  = var.db_name
  username = var.username
  port     = local.port

  # Або власний пароль зі змінної, або пароль у Secrets Manager
  password                    = var.password
  manage_master_user_password = local.manage_password ? true : null

  multi_az               = var.multi_az
  publicly_accessible    = var.publicly_accessible
  db_subnet_group_name   = aws_db_subnet_group.default.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  parameter_group_name   = aws_db_parameter_group.standard[0].name

  backup_retention_period = var.backup_retention_period
  deletion_protection     = var.deletion_protection
  skip_final_snapshot     = var.skip_final_snapshot
  apply_immediately       = true

  tags = merge(var.tags, { Name = var.name })
}
