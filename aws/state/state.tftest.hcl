mock_provider "aws" {}
variables { account_id = "123456789012" }
run "history" {
  command = plan
  assert {
    condition     = aws_s3_bucket_versioning.history.versioning_configuration[0].status == "Enabled" && aws_s3_bucket_public_access_block.private.block_public_policy && !aws_s3_bucket.state.force_destroy
    error_message = "Keep history, public blocking and deletion protection for nonempty buckets."
  }
}
