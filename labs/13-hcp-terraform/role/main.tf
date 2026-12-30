# Lets one HCP Terraform workspace get short-lived AWS credentials.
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

variable "organization" {
  description = "Your HCP Terraform organization"
  type        = string
}

variable "project" {
  description = "The HCP Terraform project that holds the workspace"
  type        = string
  default     = "Default Project"
}

variable "workspace" {
  description = "The workspace that may use the role"
  type        = string
  default     = "tfcourse-hcp"
}

resource "aws_iam_openid_connect_provider" "hcp_terraform" {
  url            = "https://app.terraform.io"
  client_id_list = ["aws.workload.identity"]
}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.hcp_terraform.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "app.terraform.io:aud"
      values   = ["aws.workload.identity"]
    }

    condition {
      test     = "StringLike"
      variable = "app.terraform.io:sub"
      values   = ["organization:${var.organization}:project:${var.project}:workspace:${var.workspace}:run_phase:*"]
    }
  }
}

resource "aws_iam_role" "hcp_terraform" {
  name               = "tfcourse-hcp-terraform"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

# The lab creates one bucket, so S3 is all it needs.
resource "aws_iam_role_policy_attachment" "s3" {
  role       = aws_iam_role.hcp_terraform.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

output "role_arn" {
  description = "Save this as TFC_AWS_RUN_ROLE_ARN in the variable set"
  value       = aws_iam_role.hcp_terraform.arn
}
