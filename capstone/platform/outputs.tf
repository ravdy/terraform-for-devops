locals {
  store_lb = kubernetes_ingress_v1.store.status[0].load_balancer[0].ingress[0].hostname
}

output "store_url" {
  description = "Address of the app on Kubernetes"
  value       = var.domain_name == null ? "http://${local.store_lb}" : "https://store.${var.domain_name}"
}

output "store_load_balancer" {
  description = "DNS name of the load balancer that the Ingress created"
  value       = local.store_lb
}
