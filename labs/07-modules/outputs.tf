output "web_url" {
  description = "Address of the load balancer"
  value       = module.web.url
}

output "site_bucket" {
  description = "Name of the bucket"
  value       = module.site_bucket.name
}
