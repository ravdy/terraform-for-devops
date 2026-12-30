terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # terraform init -backend-config=envs/dev.backend.hcl
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

# CloudFront only accepts certificates from us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = local.tags
  }
}

locals {
  tags = {
    Project   = "tfcourse-domain"
    ManagedBy = "terraform"
  }
}

variable "region" {
  description = "Region of the load balancers"
  type        = string
  default     = "us-east-1"
}

variable "domain_name" {
  description = "A domain or subdomain that you own, such as example.com"
  type        = string
}

resource "aws_route53_zone" "this" {
  name = var.domain_name
}

# ---- Certificate for CloudFront

resource "aws_acm_certificate" "this" {
  provider = aws.us_east_1

  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# ACM gives us a record to publish. Publishing it proves that we own the domain.
resource "aws_route53_record" "validation" {
  for_each = {
    for o in aws_acm_certificate.this.domain_validation_options : o.domain_name => o
    if !startswith(o.domain_name, "*.") # the wildcard needs the same record
  }

  zone_id = aws_route53_zone.this.zone_id
  name    = each.value.resource_record_name
  type    = each.value.resource_record_type
  records = [each.value.resource_record_value]
  ttl     = 60
}

# Creates nothing. It waits until the certificate is issued.
resource "aws_acm_certificate_validation" "this" {
  provider = aws.us_east_1

  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]

  timeouts {
    create = "45m"
  }
}

# ---- A second certificate for the load balancers, if they are in another Region.
# It has the same names, so the validation record above proves this one too.

resource "aws_acm_certificate" "regional" {
  count = var.region == "us-east-1" ? 0 : 1

  domain_name               = var.domain_name
  subject_alternative_names = ["*.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_acm_certificate_validation" "regional" {
  count = var.region == "us-east-1" ? 0 : 1

  certificate_arn         = aws_acm_certificate.regional[0].arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}

output "name_servers" {
  description = "Enter these at the company where you bought the domain"
  value       = aws_route53_zone.this.name_servers
}

output "certificate_arn" {
  description = "ARN of the certificate for CloudFront"
  value       = aws_acm_certificate_validation.this.certificate_arn
}
