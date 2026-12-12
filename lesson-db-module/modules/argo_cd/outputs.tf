output "argo_cd_server_service" {
  description = "Внутрішня адреса Argo CD у кластері"
  value       = "${var.name}-argocd-server.${var.namespace}.svc.cluster.local"
}

output "argo_cd_url_command" {
  description = "Команда, що показує публічну адресу Argo CD"
  value       = "kubectl -n ${var.namespace} get svc ${var.name}-argocd-server -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}

output "admin_password" {
  description = "Команда, що показує початковий пароль admin"
  value       = "kubectl -n ${var.namespace} get secret argocd-initial-admin-secret -o jsonpath={.data.password} | base64 -d"
}
