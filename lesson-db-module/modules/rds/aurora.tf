# ---------- Aurora Cluster (use_aurora = true) ----------
# count = 0 або 1: ресурси створюються лише тоді, коли Aurora увімкнена.

# Cluster Parameter Group з базовими параметрами (max_connections, log_statement, work_mem)
resource "aws_rds_cluster_parameter_group" "aurora" {
  count = var.use_aurora ? 1 : 0

  name        = "${var.name}-aurora-params"
  family      = var.parameter_group_family_aurora
  description = "Cluster parameter group for ${var.name} (${var.engine_cluster})"

  dynamic "parameter" {
    for_each = var.parameters
    content {
      name         = parameter.key
      value        = parameter.value
      apply_method = "pending-reboot"
    }
  }

  tags = var.tags
}

# Сам кластер: спільне сховище, endpoint для запису і endpoint для читання
resource "aws_rds_cluster" "aurora" {
  count = var.use_aurora ? 1 : 0

  cluster_identifier = var.name
  engine             = var.engine_cluster
  engine_version     = var.engine_version_cluster
  database_name      = var.db_name
  master_username    = var.username
  port               = local.port

  master_password             = var.password
  manage_master_user_password = local.manage_password ? true : null

  db_subnet_group_name            = aws_db_subnet_group.default.name
  vpc_security_group_ids          = [aws_security_group.rds.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.aurora[0].name

  backup_retention_period = var.backup_retention_period
  deletion_protection     = var.deletion_protection
  skip_final_snapshot     = var.skip_final_snapshot
  apply_immediately       = true

  tags = merge(var.tags, { Name = var.name })
}

# Writer — головний інстанс кластера (приймає запис)
resource "aws_rds_cluster_instance" "writer" {
  count = var.use_aurora ? 1 : 0

  identifier           = "${var.name}-writer"
  cluster_identifier   = aws_rds_cluster.aurora[0].id
  engine               = aws_rds_cluster.aurora[0].engine
  engine_version       = aws_rds_cluster.aurora[0].engine_version
  instance_class       = var.instance_class
  db_subnet_group_name = aws_db_subnet_group.default.name
  publicly_accessible  = var.publicly_accessible

  tags = merge(var.tags, { Name = "${var.name}-writer" })
}

# Readers — додаткові інстанси для читання. multi_az = true додає щонайменше одного reader-а
# (в Aurora саме репліка в іншій зоні дає відмовостійкість).
resource "aws_rds_cluster_instance" "readers" {
  count = var.use_aurora ? max(var.aurora_replica_count, var.multi_az ? 1 : 0) : 0

  identifier           = "${var.name}-reader-${count.index + 1}"
  cluster_identifier   = aws_rds_cluster.aurora[0].id
  engine               = aws_rds_cluster.aurora[0].engine
  engine_version       = aws_rds_cluster.aurora[0].engine_version
  instance_class       = var.instance_class
  db_subnet_group_name = aws_db_subnet_group.default.name
  publicly_accessible  = var.publicly_accessible

  depends_on = [aws_rds_cluster_instance.writer]

  tags = merge(var.tags, { Name = "${var.name}-reader-${count.index + 1}" })
}
