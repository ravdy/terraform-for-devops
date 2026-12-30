output "urls" {
  description = "Public addresses of the sites"
  value = {
    for k, d in aws_cloudfront_distribution.site :
    k => local.use_domain ? "https://${k}.${var.domain_name}" : "https://${d.domain_name}"
  }
}

output "distribution_ids" {
  description = "Needed to clear the cache after changing a page"
  value       = { for k, d in aws_cloudfront_distribution.site : k => d.id }
}
