# Runs with a fake AWS provider: no account, no cost.
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{}"
    }
  }

  mock_resource "aws_sqs_queue" {
    defaults = {
      arn = "arn:aws:sqs:us-east-1:111122223333:test"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/test"
    }
  }

  mock_resource "aws_lambda_function" {
    defaults = {
      arn = "arn:aws:lambda:us-east-1:111122223333:function:test"
    }
  }

  mock_resource "aws_sns_topic" {
    defaults = {
      arn = "arn:aws:sns:us-east-1:111122223333:test"
    }
  }
}

variables {
  name = "test"
  receipts_bucket = {
    name = "test-receipts"
    arn  = "arn:aws:s3:::test-receipts"
  }
}

run "failed_orders_move_aside" {
  assert {
    condition     = jsondecode(aws_sqs_queue.orders.redrive_policy).maxReceiveCount == 3
    error_message = "An order should move to the failed queue after three attempts."
  }

  assert {
    condition     = aws_sqs_queue.orders.visibility_timeout_seconds >= 6 * aws_lambda_function.receipts.timeout
    error_message = "The queue must hide an order for at least six times the function's timeout."
  }
}

run "email_is_optional" {
  command = plan

  assert {
    condition     = length(aws_sns_topic_subscription.email) == 0
    error_message = "Without an address there should be no subscription."
  }
}
