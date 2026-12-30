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
