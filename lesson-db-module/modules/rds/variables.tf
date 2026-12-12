# ---------- Головний перемикач ----------

variable "use_aurora" {
  description = "true — створити Aurora Cluster (writer + readers), false — одну звичайну RDS-базу (aws_db_instance)"
  type        = bool
  default     = false
}

# ---------- Назва і мережа ----------

variable "name" {
  description = "Назва бази: використовується в іменах інстансу/кластера, Subnet Group, Security Group і Parameter Group"
  type        = string
}

variable "vpc_id" {
  description = "ID VPC, у якій створюється база (для Security Group)"
  type        = string
}

variable "subnet_private_ids" {
  description = "ID приватних підмереж для DB Subnet Group (використовуються, коли publicly_accessible = false)"
  type        = list(string)
}

variable "subnet_public_ids" {
  description = "ID публічних підмереж для DB Subnet Group (використовуються, коли publicly_accessible = true)"
  type        = list(string)
  default     = []
}

variable "publicly_accessible" {
  description = "Чи має база публічну адресу. Для продакшну — false (база доступна лише всередині VPC)"
  type        = bool
  default     = false
}

variable "allowed_cidr_blocks" {
  description = "Мережі (CIDR), яким Security Group дозволяє підключатися до порту бази"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

# ---------- Рушій і версія ----------

variable "engine" {
  description = "Рушій звичайної RDS: postgres або mysql"
  type        = string
  default     = "postgres"
}

variable "engine_version" {
  description = "Версія рушія звичайної RDS. Можна лише мажорну (\"17\") — AWS візьме актуальну мінорну"
  type        = string
  default     = "17"
}

variable "parameter_group_family_rds" {
  description = "Сімейство Parameter Group для звичайної RDS; має відповідати рушію і версії (postgres17, mysql8.0 тощо)"
  type        = string
  default     = "postgres17"
}

variable "engine_cluster" {
  description = "Рушій Aurora: aurora-postgresql або aurora-mysql"
  type        = string
  default     = "aurora-postgresql"
}

variable "engine_version_cluster" {
  description = "Повна версія рушія Aurora (наприклад 16.6 для aurora-postgresql)"
  type        = string
  default     = "16.6"
}

variable "parameter_group_family_aurora" {
  description = "Сімейство Cluster Parameter Group для Aurora (aurora-postgresql16, aurora-mysql8.0 тощо)"
  type        = string
  default     = "aurora-postgresql16"
}

# ---------- Розмір і відмовостійкість ----------

variable "instance_class" {
  description = "Клас інстансу (і для RDS, і для кожного інстансу Aurora). Aurora PostgreSQL не підтримує db.t3.micro, мінімум db.t3.medium"
  type        = string
  default     = "db.t3.medium"
}

variable "allocated_storage" {
  description = "Розмір диска звичайної RDS у ГБ (Aurora масштабує сховище сама)"
  type        = number
  default     = 20
}

variable "multi_az" {
  description = "Відмовостійкість: для RDS — резервна копія в іншій зоні; для Aurora — щонайменше один reader"
  type        = bool
  default     = false
}

variable "aurora_replica_count" {
  description = "Кількість reader-інстансів Aurora (крім writer-а)"
  type        = number
  default     = 0
}

# ---------- База, користувач, пароль ----------

variable "db_name" {
  description = "Назва бази даних, яка створюється всередині сервера"
  type        = string
  default     = "appdb"
}

variable "username" {
  description = "Ім'я головного користувача бази"
  type        = string
  default     = "dbadmin"
}

variable "password" {
  description = "Пароль головного користувача. null — AWS згенерує пароль і збереже його в Secrets Manager"
  type        = string
  default     = null
  sensitive   = true
}

variable "port" {
  description = "Порт бази. null — 5432 для PostgreSQL і 3306 для MySQL"
  type        = number
  default     = null
}

# ---------- Parameter Group ----------

variable "parameters" {
  description = "Параметри бази в Parameter Group (назва = значення)"
  type        = map(string)
  default = {
    max_connections = "200"
    log_statement   = "ddl"
    work_mem        = "4096" # у КБ = 4 МБ
  }
}

# ---------- Бекапи і видалення ----------

variable "backup_retention_period" {
  description = "Скільки днів зберігати автоматичні бекапи (0 — вимкнено, лише для RDS)"
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Захист від видалення. Для навчального проєкту false, щоб terraform destroy спрацював"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Не робити фінальний снапшот при видаленні (true — для навчання, щоб не платити за снапшоти)"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Теги для всіх ресурсів модуля"
  type        = map(string)
  default     = {}
}
