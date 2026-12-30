terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # bucket and region come from backend.hcl:
  # terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "labs/04-app/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "app" {
  bucket_prefix = "tfcourse-app-"
}

output "bucket_name" {
  value = aws_s3_bucket.app.bucket
}
