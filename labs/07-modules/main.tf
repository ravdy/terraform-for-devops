# Three modules joined together: network, web tier and bucket.
# The capstone uses the same modules in capstone/infra.

locals {
  name = "tfcourse-dev"
}

module "vpc" {
  source = "../../capstone/modules/vpc"

  name               = local.name
  vpc_cidr           = "10.0.0.0/16"
  az_count           = 2
  single_nat_gateway = true
}

module "web" {
  source = "../../capstone/modules/web"

  name               = local.name
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
}

module "site_bucket" {
  source = "../../capstone/modules/s3-bucket"

  name_prefix   = "${local.name}-site-"
  force_destroy = true
}
