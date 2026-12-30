# Lecture 12.1: somebody has to do something outside Terraform in between.

resource "aws_s3_bucket" "inbox" {
  bucket_prefix = "tfcourse-inbox-"
  force_destroy = true
}

# A supplier uploads this file. Until then, reading it fails.
data "aws_s3_object" "prices" {
  bucket = aws_s3_bucket.inbox.bucket
  key    = "prices.csv"
}

# Tells other programs which version of the price list to use.
resource "aws_ssm_parameter" "price_list" {
  name  = "/tfcourse/price-list-version"
  type  = "String"
  value = data.aws_s3_object.prices.etag
}

output "inbox" {
  description = "The supplier uploads prices.csv here"
  value       = aws_s3_bucket.inbox.bucket
}
