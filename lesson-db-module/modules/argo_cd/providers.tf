# Провайдер Helm отримуємо з кореневого main.tf (так само, як у модулі jenkins)
terraform {
  required_providers {
    helm = {
      source = "hashicorp/helm"
    }
  }
}
