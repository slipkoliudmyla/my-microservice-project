# ---------- Спільні ресурси для RDS і Aurora ----------

locals {
  # Порт за замовчуванням залежить від рушія: PostgreSQL — 5432, MySQL — 3306
  engine_family = var.use_aurora ? var.engine_cluster : var.engine
  default_port  = length(regexall("postgres", local.engine_family)) > 0 ? 5432 : 3306
  port          = coalesce(var.port, local.default_port)

  # Якщо пароль не задано, AWS сам згенерує його й збереже в Secrets Manager
  manage_password = var.password == null
}

# DB Subnet Group: у яких підмережах VPC може жити база.
# Публічна база — у публічних підмережах, звичайна (рекомендовано) — у приватних.
resource "aws_db_subnet_group" "default" {
  name        = "${var.name}-subnet-group"
  description = "Subnet group for ${var.name}"
  subnet_ids  = var.publicly_accessible ? var.subnet_public_ids : var.subnet_private_ids

  tags = merge(var.tags, { Name = "${var.name}-subnet-group" })
}

# Security Group: хто може підключатися до бази і на який порт
resource "aws_security_group" "rds" {
  name        = "${var.name}-sg"
  description = "Access to ${var.name} database"
  vpc_id      = var.vpc_id

  # Вхідні з'єднання лише на порт бази й лише з дозволених мереж (за замовчуванням — з нашої VPC)
  ingress {
    description = "Database port"
    from_port   = local.port
    to_port     = local.port
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # Вихідний трафік дозволено весь
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.tags, { Name = "${var.name}-sg" })
}
