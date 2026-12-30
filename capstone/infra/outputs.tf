output "region" {
  description = "Region of this environment"
  value       = var.region
}

output "environment" {
  description = "Environment name"
  value       = var.environment
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "web_url" {
  description = "Address of the EC2 web tier"
  value       = local.web_url
}

output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.eks.cluster_name
}

output "site_bucket" {
  description = "Bucket that holds the app's web pages"
  value = {
    name = module.bucket["site"].name
    arn  = module.bucket["site"].arn
  }
}

output "web_load_balancer" {
  description = "Web tier load balancer, for DNS records and alarms"
  value       = module.web.load_balancer
}

output "database" {
  description = "Where the database is, and where its password is kept"
  value       = module.database.connection
}

output "api_repository_url" {
  description = "Push the app's image here"
  value       = aws_ecr_repository.api.repository_url
}

output "orders" {
  description = "The order queue, the failed orders and the receipts"
  value = {
    queue           = module.orders.queue
    failed_queue    = module.orders.failed_queue
    function_name   = module.orders.function_name
    receipts_bucket = module.bucket["receipts"].name
  }
}
