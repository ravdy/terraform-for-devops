data "aws_acm_certificate" "this" {
  count = var.domain_name == null ? 0 : 1

  domain      = var.domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

data "aws_ec2_managed_prefix_list" "cloudfront" {
  count = var.cloudfront_only ? 1 : 0

  name = "com.amazonaws.global.cloudfront.origin-facing"
}

locals {
  https_annotations = merge(
    var.domain_name == null ? {} : {
      "alb.ingress.kubernetes.io/certificate-arn" = data.aws_acm_certificate.this[0].arn
    },
    # Open to everyone: listen on both ports, and send HTTP visitors to HTTPS.
    var.domain_name == null || var.cloudfront_only ? {} : {
      "alb.ingress.kubernetes.io/listen-ports" = jsonencode([{ HTTP = 80 }, { HTTPS = 443 }])
      "alb.ingress.kubernetes.io/ssl-redirect" = "443"
    },
    # Behind CloudFront: HTTPS only, and only from CloudFront's addresses.
    !var.cloudfront_only ? {} : {
      "alb.ingress.kubernetes.io/listen-ports"                = jsonencode([{ HTTPS = 443 }])
      "alb.ingress.kubernetes.io/security-group-prefix-lists" = data.aws_ec2_managed_prefix_list.cloudfront[0].id
    },
  )
}
