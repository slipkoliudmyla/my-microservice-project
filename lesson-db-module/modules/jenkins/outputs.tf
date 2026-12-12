output "jenkins_release_name" {
  description = "Назва Helm-релізу Jenkins"
  value       = helm_release.jenkins.name
}

output "jenkins_namespace" {
  description = "Namespace, у якому працює Jenkins"
  value       = helm_release.jenkins.namespace
}

output "jenkins_url_command" {
  description = "Команда, що показує адресу Jenkins (EXTERNAL-IP LoadBalancer)"
  value       = "kubectl -n ${helm_release.jenkins.namespace} get svc jenkins -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
}

output "jenkins_admin_password_command" {
  description = "Команда, що показує пароль admin"
  value       = "kubectl -n ${helm_release.jenkins.namespace} get secret jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d"
}
