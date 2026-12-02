# Версії Terraform і провайдерів
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

# Провайдер AWS: усі ресурси створюються в регіоні us-west-2 (Орегон)
provider "aws" {
  region = var.region
}

locals {
  cluster_name = "lesson-8-9-eks"
}

# ---------- Інфраструктура (як у lesson-7) ----------
# Модулі jenkins і argo_cd автоматично отримують провайдери aws, helm і kubernetes, оголошені нижче.

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "slipko-terraform-state-lesson-8-9" # Ім'я S3-бакета (має бути унікальним у всьому AWS)
  table_name  = "terraform-locks"
}

module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["us-west-2a", "us-west-2b", "us-west-2c"]
  vpc_name           = "lesson-8-9-vpc"
  cluster_name       = local.cluster_name
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-8-9-django"
  scan_on_push = true
}

module "eks" {
  source             = "./modules/eks"
  cluster_name       = local.cluster_name
  kubernetes_version = "1.33"
  subnet_ids         = concat(module.vpc.public_subnets, module.vpc.private_subnets)
  node_subnet_ids    = module.vpc.private_subnets
  instance_types     = ["t3.medium"]
  desired_size       = 2
  min_size           = 2
  max_size           = 3
}

# ---------- Підключення Helm і Kubernetes до кластера ----------
# Дані про кластер читаються після того, як модуль eks його створить.
data "aws_eks_cluster" "eks" {
  name = module.eks.cluster_name
}

# Тимчасовий IAM-токен для доступу до Kubernetes API (без kubeconfig)
data "aws_eks_cluster_auth" "eks" {
  name = module.eks.cluster_name
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.eks.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.eks.token
}

provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.eks.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.eks.token
  }
}

# ---------- CI: Jenkins ----------
module "jenkins" {
  source            = "./modules/jenkins"
  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  ecr_registry      = split("/", module.ecr.repository_url)[0]
  ecr_repository    = module.ecr.repository_name
  git_repo_url      = var.git_repo_url
  git_branch        = var.git_branch
  github_username   = var.github_username
  github_token      = var.github_token

  depends_on = [module.eks]
}

# ---------- CD: Argo CD ----------
module "argo_cd" {
  source        = "./modules/argo_cd"
  namespace     = "argocd"
  chart_version = "5.46.4"
  git_repo_url  = var.git_repo_url
  git_branch    = var.git_branch

  depends_on = [module.eks]
}
