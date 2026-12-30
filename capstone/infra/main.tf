locals {
  name    = "tfcourse-${var.environment}"
  web_url = var.domain_name == null ? module.web.url : "https://web.${var.domain_name}"
}

# Created by capstone/domain. Skipped until you set domain_name.
data "aws_acm_certificate" "this" {
  count = var.domain_name == null ? 0 : 1

  domain      = var.domain_name
  statuses    = ["ISSUED"]
  most_recent = true
}

module "vpc" {
  source = "../modules/vpc"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  single_nat_gateway = var.single_nat_gateway
}

module "web" {
  source = "../modules/web"

  name               = local.name
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
  capacity           = var.web_capacity
  certificate_arn    = one(data.aws_acm_certificate.this[*].arn)
  cloudfront_only    = var.cloudfront_only
  title              = "Store back office"
}

module "site_bucket" {
  source = "../modules/s3-bucket"

  name_prefix   = "${local.name}-site-"
  force_destroy = var.environment != "prod"
}

module "eks" {
  source = "../modules/eks"

  name                 = local.name
  kubernetes_version   = var.kubernetes_version
  subnet_ids           = module.vpc.private_subnet_ids
  public_access_cidrs  = var.api_allowed_cidrs
  admin_principal_arns = var.cluster_admin_arns
  node_group           = var.node_group
}

module "database" {
  source = "../modules/database"

  name                       = local.name
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.isolated_subnet_ids
  allowed_security_group_ids = { eks = module.eks.cluster_security_group_id }
  multi_az                   = var.environment == "prod"
  backup_days                = var.environment == "prod" ? 30 : 7
  protect                    = var.environment == "prod"
}

module "receipts_bucket" {
  source = "../modules/s3-bucket"

  name_prefix   = "${local.name}-receipts-"
  force_destroy = var.environment != "prod"
}

module "orders" {
  source = "../modules/orders"

  name            = local.name
  shop_email      = var.shop_email
  receipts_bucket = module.receipts_bucket
}

# A check warns when something is wrong, but never blocks the apply.
check "web_tier_responds" {
  data "http" "web" {
    url = local.web_url
  }

  assert {
    condition     = data.http.web.status_code == 200
    error_message = "The web tier returned ${data.http.web.status_code}. New instances can need a few minutes."
  }
}
