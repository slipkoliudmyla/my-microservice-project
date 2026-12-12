# Lesson DB module — універсальний Terraform-модуль `rds`

Один модуль `modules/rds` створює **або звичайну RDS-базу** (`aws_db_instance`), **або Aurora Cluster** (`aws_rds_cluster` + writer), залежно від прапора `use_aurora`. В обох випадках він сам створює **DB Subnet Group**, **Security Group** і **Parameter Group** з базовими параметрами (`max_connections`, `log_statement`, `work_mem`).

Решта проєкту (S3-бекенд, VPC, ECR, EKS, Jenkins, Argo CD, Helm-чарт Django) перенесена з `lesson-8-9` без змін, змінено лише назви ресурсів на `lesson-db-module-*`.

## Структура модуля

```
modules/rds/
├── shared.tf      # DB Subnet Group + Security Group (спільні для RDS і Aurora)
├── rds.tf         # aws_db_parameter_group + aws_db_instance          (use_aurora = false)
├── aurora.tf      # aws_rds_cluster_parameter_group + aws_rds_cluster
│                  # + writer + readers                                 (use_aurora = true)
├── variables.tf   # Усі змінні з типами, описами й дефолтами
└── outputs.tf     # endpoint, reader_endpoint, port, security_group_id тощо
```

## Як працює перемикач `use_aurora`

| `use_aurora` | Що створюється |
|---|---|
| `false` (за замовчуванням) | `aws_db_subnet_group` + `aws_security_group` + `aws_db_parameter_group` + **одна** `aws_db_instance` |
| `true` | `aws_db_subnet_group` + `aws_security_group` + `aws_rds_cluster_parameter_group` + `aws_rds_cluster` + `aws_rds_cluster_instance` **writer** (+ readers, якщо задано) |

Технічно це зроблено через `count = var.use_aurora ? 1 : 0` (і навпаки): ресурси «іншого» типу просто не створюються. Outputs теж обирають значення через умову, тож назви виводів однакові для обох варіантів.

## Приклад використання

```hcl
module "rds" {
  source = "./modules/rds"

  name       = "lesson-db-module-db"
  use_aurora = false            # true — Aurora Cluster

  # Звичайна RDS
  engine                     = "postgres"
  engine_version             = "17"
  parameter_group_family_rds = "postgres17"

  # Aurora
  engine_cluster                = "aurora-postgresql"
  engine_version_cluster        = "16.6"
  parameter_group_family_aurora = "aurora-postgresql16"
  aurora_replica_count          = 0

  # Спільне
  instance_class      = "db.t3.medium"
  allocated_storage   = 20
  multi_az            = false
  db_name             = "appdb"
  username            = "dbadmin"
  vpc_id              = module.vpc.vpc_id
  subnet_private_ids  = module.vpc.private_subnets
  subnet_public_ids   = module.vpc.public_subnets
  publicly_accessible = false
  allowed_cidr_blocks = ["10.0.0.0/16"]

  parameters = {
    max_connections = "200"
    log_statement   = "ddl"
    work_mem        = "4096"
  }

  tags = {
    Environment = "lesson-db-module"
  }
}
```

Мінімальний виклик (усе інше — дефолти):

```hcl
module "rds" {
  source             = "./modules/rds"
  name               = "my-db"
  vpc_id             = module.vpc.vpc_id
  subnet_private_ids = module.vpc.private_subnets
}
```

## Змінні модуля

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `use_aurora` | `bool` | `false` | `true` — Aurora Cluster, `false` — одна звичайна RDS |
| `name` | `string` | — (обов'язкова) | Назва бази; з неї формуються імена інстансу/кластера, Subnet Group, Security Group, Parameter Group |
| `vpc_id` | `string` | — (обов'язкова) | VPC для Security Group |
| `subnet_private_ids` | `list(string)` | — (обов'язкова) | Приватні підмережі для DB Subnet Group |
| `subnet_public_ids` | `list(string)` | `[]` | Публічні підмережі (використовуються, якщо `publicly_accessible = true`) |
| `publicly_accessible` | `bool` | `false` | Чи має база публічну адресу |
| `allowed_cidr_blocks` | `list(string)` | `["10.0.0.0/16"]` | Хто може підключатися до порту бази (правило Security Group) |
| `engine` | `string` | `"postgres"` | Рушій звичайної RDS: `postgres` або `mysql` |
| `engine_version` | `string` | `"17"` | Версія рушія RDS; можна лише мажорну — AWS візьме актуальну мінорну |
| `parameter_group_family_rds` | `string` | `"postgres17"` | Сімейство Parameter Group для RDS (має відповідати рушію й версії) |
| `engine_cluster` | `string` | `"aurora-postgresql"` | Рушій Aurora: `aurora-postgresql` або `aurora-mysql` |
| `engine_version_cluster` | `string` | `"16.6"` | Повна версія Aurora |
| `parameter_group_family_aurora` | `string` | `"aurora-postgresql16"` | Сімейство Cluster Parameter Group для Aurora |
| `instance_class` | `string` | `"db.t3.medium"` | Клас інстансу (RDS і кожен інстанс Aurora). Aurora PostgreSQL не підтримує `db.t3.micro` |
| `allocated_storage` | `number` | `20` | Диск RDS у ГБ (Aurora масштабує сховище сама) |
| `multi_az` | `bool` | `false` | RDS — резервна копія в іншій зоні; Aurora — щонайменше один reader |
| `aurora_replica_count` | `number` | `0` | Кількість reader-інстансів Aurora |
| `db_name` | `string` | `"appdb"` | Назва бази всередині сервера |
| `username` | `string` | `"dbadmin"` | Головний користувач |
| `password` | `string` (sensitive) | `null` | Пароль. `null` — AWS згенерує його й збереже в Secrets Manager |
| `port` | `number` | `null` | Порт; `null` — 5432 для PostgreSQL, 3306 для MySQL |
| `parameters` | `map(string)` | `max_connections = 200`, `log_statement = ddl`, `work_mem = 4096` | Параметри для Parameter Group |
| `backup_retention_period` | `number` | `7` | Скільки днів зберігати автоматичні бекапи |
| `deletion_protection` | `bool` | `false` | Захист від видалення (для навчання вимкнено, щоб працював `terraform destroy`) |
| `skip_final_snapshot` | `bool` | `true` | Не робити фінальний снапшот при видаленні |
| `tags` | `map(string)` | `{}` | Теги для всіх ресурсів модуля |

## Outputs модуля

| Output | Опис |
|---|---|
| `endpoint` | Адреса для підключення (для Aurora — writer endpoint) |
| `reader_endpoint` | Адреса для читання (лише Aurora) |
| `port` | Порт бази |
| `db_name`, `username` | Назва бази й користувач |
| `master_password_secret_arn` | ARN секрету з паролем у Secrets Manager |
| `security_group_id` | ID Security Group |
| `subnet_group_name` | Назва DB Subnet Group |
| `parameter_group_name` | Назва Parameter Group (для Aurora — Cluster Parameter Group) |

## Як змінити тип БД, engine, клас інстансу

**RDS → Aurora.** Поставте `use_aurora = true` (у кореневому проєкті — змінна `db_use_aurora`):

```bash
terraform apply -var="db_use_aurora=true"
```

Terraform видалить `aws_db_instance` і створить Aurora Cluster з writer-ом. Дані не переносяться — це нова база.

**PostgreSQL → MySQL.** Змініть рушій, версію і сімейство Parameter Group, а також параметри (`log_statement` і `work_mem` є лише в PostgreSQL):

```hcl
# звичайна RDS
engine                     = "mysql"
engine_version             = "8.0"
parameter_group_family_rds = "mysql8.0"

# або Aurora
engine_cluster                = "aurora-mysql"
engine_version_cluster        = "8.0.mysql_aurora.3.08.0"
parameter_group_family_aurora = "aurora-mysql8.0"

parameters = {
  max_connections = "200"
  general_log     = "0"
}
```

Порт сам зміниться на 3306, Security Group оновиться автоматично.

**Інша версія.** Змініть `engine_version` / `engine_version_cluster` **і** відповідне сімейство Parameter Group (`postgres16`, `aurora-postgresql15` тощо) — вони мають збігатися за мажорною версією. Доступні версії:

```bash
aws rds describe-db-engine-versions --engine postgres --query "DBEngineVersions[].EngineVersion"
aws rds describe-db-engine-versions --engine aurora-postgresql --query "DBEngineVersions[].EngineVersion"
```

**Клас інстансу.** `instance_class = "db.t3.large"`, `"db.r6g.large"` тощо. Для Aurora мінімум — `db.t3.medium`.

**Відмовостійкість.** `multi_az = true` (RDS — standby в іншій зоні; Aurora — один reader) або `aurora_replica_count = 2` для кількох reader-ів.

**Свій пароль замість Secrets Manager.** Передайте `password` (не зберігайте його у файлах Git — краще `TF_VAR_...` або `terraform.tfvars`, який у `.gitignore`).

## Як запустити

Потрібно: Terraform ≥ 1.5, AWS CLI (`aws configure`).

```bash
cd lesson-db-module
cp terraform.tfvars.example terraform.tfvars   # GitHub-логін і токен для модуля jenkins

# 1) перший запуск: закоментуйте backend "s3" у backend.tf
terraform init

# 2) лише база (швидко й дешевше — без EKS, Jenkins і Argo CD)
terraform apply -target=module.vpc -target=module.rds

# або Aurora
terraform apply -target=module.vpc -target=module.rds -var="db_use_aurora=true"

# 3) або весь проєкт (як у lesson-8-9)
terraform apply -target=module.s3_backend -target=module.vpc -target=module.ecr -target=module.eks
terraform apply
```

Перевірка:

```bash
terraform output db_endpoint
aws rds describe-db-instances --query "DBInstances[].{id:DBInstanceIdentifier,status:DBInstanceStatus,engine:Engine}"
aws rds describe-db-clusters  --query "DBClusters[].{id:DBClusterIdentifier,status:Status,engine:Engine}"

# Пароль, згенерований AWS
aws secretsmanager get-secret-value --secret-id "$(terraform output -raw db_password_secret_arn)" --query SecretString
```

База приватна (`publicly_accessible = false`), тому підключатися до неї можна лише зсередини VPC — наприклад, з пода в EKS:

```bash
kubectl run psql --rm -it --image=postgres:17 -- psql -h <db_endpoint> -U dbadmin -d appdb
```

## Видалення ресурсів

RDS, Aurora, NAT Gateway і EKS коштують грошей щогодини:

```bash
terraform destroy
```

`terraform destroy` видаляє і S3-бакет зі стейтом, тож наступного разу знову почніть із кроку «перший запуск».
