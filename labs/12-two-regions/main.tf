# Lecture 12.4: one project, two Regions.
terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

# The default. Everything uses it, unless you say something else.
provider "aws" {
  region = "us-east-1"
}

# The second one has a name.
provider "aws" {
  alias  = "ireland"
  region = "eu-west-1"
}

resource "aws_s3_bucket" "reports" {
  bucket_prefix = "tfcourse-reports-"
}

resource "aws_s3_bucket" "reports_copy" {
  provider = aws.ireland

  bucket_prefix = "tfcourse-reports-copy-"
}

# A whole module in the second Region.
module "logs_in_ireland" {
  source = "../../capstone/modules/s3-bucket"

  providers = {
    aws = aws.ireland
  }

  name_prefix = "tfcourse-logs-"
}

output "regions" {
  description = "Where each bucket is"
  value = {
    reports      = aws_s3_bucket.reports.bucket_region
    reports_copy = aws_s3_bucket.reports_copy.bucket_region
  }
}
