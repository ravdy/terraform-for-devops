data "aws_route53_zone" "this" {
  name = var.domain_name
}

data "aws_acm_certificate" "this" {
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
  for_each = local.sites

  zone_id = data.aws_route53_zone.this.zone_id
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
  aliases         = ["${each.key}.${var.domain_name}"]
  price_class     = "PriceClass_200"
  web_acl_id      = aws_wafv2_web_acl.edge.arn

  origin {
    origin_id   = "load-balancer"
    domain_name = aws_route53_record.origin[each.key].fqdn

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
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
    acm_certificate_arn      = data.aws_acm_certificate.this.arn
    minimum_protocol_version = "TLSv1.2_2021"
    ssl_support_method       = "sni-only"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
}

# The names that people type.
resource "aws_route53_record" "site" {
  for_each = aws_cloudfront_distribution.site

  zone_id = data.aws_route53_zone.this.zone_id
  name    = "${each.key}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = each.value.domain_name
    zone_id                = each.value.hosted_zone_id
    evaluate_target_health = false
  }
}
