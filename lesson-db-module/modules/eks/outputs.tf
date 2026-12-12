output "cluster_name" {
  description = "Назва EKS-кластера"
  value       = aws_eks_cluster.eks.name
}

output "cluster_endpoint" {
  description = "Адреса API-сервера Kubernetes"
  value       = aws_eks_cluster.eks.endpoint
}

output "cluster_ca_certificate" {
  description = "Сертифікат кластера (base64)"
  value       = aws_eks_cluster.eks.certificate_authority[0].data
}

output "node_role_arn" {
  description = "ARN IAM-ролі робочих нод"
  value       = aws_iam_role.nodes.arn
}

output "oidc_provider_arn" {
  description = "ARN OIDC-провайдера (для IRSA)"
  value       = aws_iam_openid_connect_provider.oidc.arn
}

output "oidc_provider_url" {
  description = "URL OIDC-провайдера (для IRSA)"
  value       = aws_iam_openid_connect_provider.oidc.url
}
