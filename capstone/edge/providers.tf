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

# CloudFront's firewall and metrics live in us-east-1.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project     = "tfcourse"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

data "terraform_remote_state" "layer" {
  for_each = toset(["infra", "platform"])

  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/${each.key}.tfstate"
    region = "us-east-1"
  }
}

locals {
  name     = "tfcourse-${var.environment}"
  infra    = data.terraform_remote_state.layer["infra"].outputs
  platform = data.terraform_remote_state.layer["platform"].outputs
}
