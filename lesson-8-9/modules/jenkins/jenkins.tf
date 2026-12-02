# ---------- StorageClass для дисків EBS ----------
# Jenkins зберігає налаштування й історію збірок на диску (PVC).
# Цей клас за замовчуванням каже Kubernetes створювати диски gp3 через EBS CSI Driver.
resource "kubernetes_storage_class_v1" "ebs_sc" {
  metadata {
    name = "ebs-sc"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type = "gp3"
  }
}

# ---------- Namespace ----------
resource "kubernetes_namespace_v1" "jenkins" {
  metadata {
    name = var.namespace
  }
}

# ---------- IRSA: IAM-роль для пуша образів у ECR ----------
# Роль може взяти лише сервіс-акаунт jenkins-sa з namespace jenkins
resource "aws_iam_role" "jenkins_kaniko_role" {
  name = "${var.cluster_name}-jenkins-kaniko-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect = "Allow",
      Principal = {
        Federated = var.oidc_provider_arn
      },
      Action = "sts:AssumeRoleWithWebIdentity",
      Condition = {
        StringEquals = {
          "${replace(var.oidc_provider_url, "https://", "")}:sub" = "system:serviceaccount:${var.namespace}:${var.service_account_name}"
        }
      }
    }]
  })
}

# Права: увійти в ECR і завантажити туди шари образу
resource "aws_iam_role_policy" "jenkins_ecr_policy" {
  name = "${var.cluster_name}-jenkins-kaniko-ecr-policy"
  role = aws_iam_role.jenkins_kaniko_role.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect = "Allow",
      Action = [
        "ecr:GetAuthorizationToken",
        "ecr:BatchCheckLayerAvailability",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:PutImage",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:DescribeRepositories"
      ],
      Resource = "*"
    }]
  })
}

# Сервіс-акаунт Kubernetes, прив'язаний до IAM-ролі анотацією (це і є IRSA).
# Його використовують і контролер Jenkins, і поди-агенти з Kaniko.
resource "kubernetes_service_account_v1" "jenkins_sa" {
  metadata {
    name      = var.service_account_name
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.jenkins_kaniko_role.arn
    }
  }
}

# ---------- Сам Jenkins (офіційний Helm-чарт) ----------
resource "helm_release" "jenkins" {
  name       = "jenkins"
  namespace  = kubernetes_namespace_v1.jenkins.metadata[0].name
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  timeout    = 900

  # values.yaml — шаблон: Terraform підставляє адресу ECR, репозиторій і гілку
  values = [
    templatefile("${path.module}/values.yaml", {
      service_account_name = var.service_account_name
      ecr_registry         = var.ecr_registry
      ecr_repository       = var.ecr_repository
      git_repo_url         = var.git_repo_url
      git_branch           = var.git_branch
    })
  ]

  # Логін і токен GitHub не пишемо у файли — передаємо як чутливі значення.
  # Jenkins отримає їх як змінні середовища, а JCasC створить із них credentials.
  set_sensitive {
    name  = "controller.containerEnv[0].name"
    value = "GITHUB_USERNAME"
  }
  set_sensitive {
    name  = "controller.containerEnv[0].value"
    value = var.github_username
  }
  set_sensitive {
    name  = "controller.containerEnv[1].name"
    value = "GITHUB_TOKEN"
  }
  set_sensitive {
    name  = "controller.containerEnv[1].value"
    value = var.github_token
  }

  depends_on = [
    kubernetes_storage_class_v1.ebs_sc,
    kubernetes_service_account_v1.jenkins_sa
  ]
}
