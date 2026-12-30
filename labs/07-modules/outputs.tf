output "web_url" {
  description = "Address of the load balancer"
  value       = module.web.url
}

output "buckets" {
  description = "Name of each bucket"
  value       = { for key, bucket in module.bucket : key => bucket.name }
}
