variable "account_id" { type = string }
provider "aws" {
  region              = "us-east-1"
  allowed_account_ids = [var.account_id]
}
resource "aws_vpc" "adopted" {
  cidr_block = "10.93.0.0/16"
  tags       = { Name = "course-import-only" }
}
