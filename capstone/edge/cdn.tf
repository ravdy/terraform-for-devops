# The zone and the certificate exist only if you use a domain of your own.
data "aws_route53_zone" "this" {
  count = local.use_domain ? 1 : 0

  name = var.domain_name
}

data "aws_acm_certificate" "this" {
  count = local.use_domain ? 1 : 0

  domain      = var.domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer" {
  name = "Managed-AllViewerExceptHostHeader"
}

locals {
  use_domain = var.domain_name != null

  # One entry for each public site. Everything else in this layer follows this map.
  sites = {
    store = {
      origin = local.platform.store_load_balancer
      alarms = { "5xxErrorRate" = 5, "4xxErrorRate" = 50 } # percent of requests
    }
    web = {
      origin = local.infra.web_load_balancer.dns_name
      alarms = { "5xxErrorRate" = 5 }
    }
  }
}

# Names for the load balancers themselves, so their certificate matches.
resource "aws_route53_record" "origin" {
  for_each = local.use_domain ? local.sites : {}

  zone_id = data.aws_route53_zone.this[0].zone_id
  name    = "${each.key}-origin.${var.domain_name}"
  type    = "CNAME"
  records = [each.value.origin]
  ttl     = 60
}

resource "aws_cloudfront_distribution" "site" {
  for_each = local.sites

  enabled         = true
  is_ipv6_enabled = true
  comment         = "${local.name} ${each.key}"
  aliases         = local.use_domain ? ["${each.key}.${var.domain_name}"] : null
  price_class     = "PriceClass_200"
  web_acl_id      = aws_wafv2_web_acl.edge.arn

  origin {
    origin_id   = "load-balancer"
    domain_name = local.use_domain ? aws_route53_record.origin[each.key].fqdn : each.value.origin

    custom_origin_config {
      http_port  = 80
      https_port = 443
      # Without a domain, the load balancers have no certificate and speak plain HTTP.
      origin_protocol_policy = local.use_domain ? "https-only" : "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # Pages: keep copies close to users.
  default_cache_behavior {
    target_origin_id       = "load-balancer"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
    compress               = true
  }

  # API calls: never cache, and pass everything through.
  ordered_cache_behavior {
    path_pattern             = "/api/*"
    target_origin_id         = "load-balancer"
    viewer_protocol_policy   = "https-only"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id
  }

  viewer_certificate {
    # Without a domain, visitors use CloudFront's own address and certificate.
    cloudfront_default_certificate = local.use_domain ? null : true
    acm_certificate_arn            = one(data.aws_acm_certificate.this[*].arn)
    minimum_protocol_version       = local.use_domain ? "TLSv1.2_2021" : null
    ssl_support_method             = local.use_domain ? "sni-only" : null
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
}

# The names that people type.
resource "aws_route53_record" "site" {
  for_each = local.use_domain ? aws_cloudfront_distribution.site : {}

  zone_id = data.aws_route53_zone.this[0].zone_id
  name    = "${each.key}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = each.value.domain_name
    zone_id                = each.value.hosted_zone_id
    evaluate_target_health = false
  }
}
