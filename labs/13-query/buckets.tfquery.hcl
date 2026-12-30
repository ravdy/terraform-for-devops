# Lists the S3 buckets in this account and Region. It changes nothing.
list "aws_s3_bucket" "all" {
  provider = aws
  limit    = 50
}
