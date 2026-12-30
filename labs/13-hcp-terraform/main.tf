terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Replaces the backend block. HCP Terraform keeps the state and runs the plans.
  cloud {
    organization = "YOUR_ORGANIZATION"

    workspaces {
      name = "tfcourse-hcp"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket_prefix = "tfcourse-hcp-"
}

output "bucket_name" {
  value = aws_s3_bucket.example.bucket
}
