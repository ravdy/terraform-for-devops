mock_provider "aws" {}

run "blocks_public_access" {
  command = plan

  variables {
    name_prefix = "tfcourse-test-"
  }

  assert {
    condition     = aws_s3_bucket_public_access_block.this.restrict_public_buckets
    error_message = "Every bucket must block public access."
  }
}

run "rejects_uppercase_names" {
  command = plan

  variables {
    name_prefix = "TfCourse-"
  }

  expect_failures = [var.name_prefix]
}
