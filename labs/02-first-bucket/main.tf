terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Terraform adds a unique suffix, because bucket names are global.
resource "aws_s3_bucket" "first" {
  bucket_prefix = "my-first-terraform-"

  tags = {
    Name = "My first Terraform bucket"
  }
}
