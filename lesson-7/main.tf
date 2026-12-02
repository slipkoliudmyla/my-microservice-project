# Версії Terraform і провайдера AWS
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Провайдер AWS: усі ресурси створюються в регіоні us-west-2 (Орегон)
provider "aws" {
  region = "us-west-2"
}

locals {
  cluster_name = "lesson-7-eks"
}

# Підключаємо модуль S3 та DynamoDB (віддалений стейт)
module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "slipko-terraform-state-lesson-7" # Ім'я S3-бакета (має бути унікальним у всьому AWS)
  table_name  = "terraform-locks"                 # Ім'я таблиці DynamoDB для блокування стейтів
}

# Підключаємо модуль VPC (та сама мережа, що й у lesson-5)
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  vpc_name           = "lesson-7-vpc"
  cluster_name       = local.cluster_name
}

# Підключаємо модуль ECR (сюди завантажуємо Docker-образ Django)
module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-7-django"
  scan_on_push = true
}

# Підключаємо модуль EKS (кластер Kubernetes у нашій VPC)
module "eks" {
  source             = "./modules/eks"
  cluster_name       = local.cluster_name
  kubernetes_version = "1.33"
  # Control plane бачить усі підмережі, а робочі ноди живуть у приватних (вихід в інтернет через NAT)
  subnet_ids      = concat(module.vpc.public_subnets, module.vpc.private_subnets)
  node_subnet_ids = module.vpc.private_subnets
  instance_types  = ["t3.medium"]
  desired_size    = 2
  min_size        = 2
  max_size        = 3
}
