terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.6"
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
    tags = {
      Project     = "tfcourse"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
