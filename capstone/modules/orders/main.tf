locals {
  function_name   = "${var.name}-receipts"
  timeout_seconds = 30
}

# ---- Queues: new orders wait here, and orders that keep failing move aside

resource "aws_sqs_queue" "failed_orders" {
  name                      = "${var.name}-store-orders-failed"
  message_retention_seconds = 14 * 24 * 60 * 60 # 14 days, the longest that SQS allows
}

resource "aws_sqs_queue" "orders" {
  name = "${var.name}-store-orders"

  # While one function works on an order, nobody else can see it.
  # AWS recommends at least six times the function's timeout.
  visibility_timeout_seconds = 6 * local.timeout_seconds

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.failed_orders.arn
    maxReceiveCount     = var.max_attempts
  })
}

# ---- Email to the shop team

resource "aws_sns_topic" "orders" {
  name = "${var.name}-store-orders"
}

resource "aws_sns_topic_subscription" "email" {
  count = var.shop_email == null ? 0 : 1

  topic_arn = aws_sns_topic.orders.arn
  protocol  = "email"
  endpoint  = var.shop_email
}

# ---- What the function may do

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "function" {
  statement {
    actions   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"]
    resources = [aws_sqs_queue.orders.arn]
  }

  statement {
    actions   = ["s3:PutObject"]
    resources = ["${var.receipts_bucket.arn}/receipts/*"]
  }

  statement {
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.orders.arn]
  }

  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.function.arn}:*"]
  }
}

resource "aws_iam_role" "function" {
  name_prefix        = "${var.name}-receipts-"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_role_policy" "function" {
  name_prefix = "receipts-"
  role        = aws_iam_role.function.id
  policy      = data.aws_iam_policy_document.function.json
}

# ---- The function

# Lambda takes a zip file, so Terraform makes one from the code.
data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/receipt.py"
  output_path = "${path.module}/build/receipt.zip"
}

# Lambda would create this group itself, but then it would keep logs forever.
resource "aws_cloudwatch_log_group" "function" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = 14
}

resource "aws_lambda_function" "receipts" {
  function_name    = local.function_name
  role             = aws_iam_role.function.arn
  runtime          = "python3.13"
  handler          = "receipt.handler"
  architectures    = ["arm64"]
  timeout          = local.timeout_seconds
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256

  environment {
    variables = {
      RECEIPTS_BUCKET = var.receipts_bucket.name
      TOPIC_ARN       = aws_sns_topic.orders.arn
    }
  }

  lifecycle {
    # Try the new code straight away, instead of waiting for the next order.
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.aws_lambda_invoke.smoke_test]
    }
  }

  # The test runs right after an update, so the permissions must be ready too.
  depends_on = [aws_cloudwatch_log_group.function, aws_iam_role_policy.function]
}

# An action runs an operation. It is not a resource, so it has no state.
# An empty batch proves that the code loads, and writes no receipt.
action "aws_lambda_invoke" "smoke_test" {
  config {
    function_name = local.function_name
    payload       = jsonencode({ Records = [] })
  }
}

# ---- Lambda reads the queue and calls the function

# Holds a value and creates nothing. A new value rebuilds the trigger below.
resource "terraform_data" "trigger" {
  input = var.trigger_version
}

resource "aws_lambda_event_source_mapping" "orders" {
  event_source_arn = aws_sqs_queue.orders.arn
  function_name    = aws_lambda_function.receipts.arn
  batch_size       = 10

  # If one order in a batch fails, only that one is tried again.
  function_response_types = ["ReportBatchItemFailures"]

  lifecycle {
    replace_triggered_by = [terraform_data.trigger]
  }

  # The function needs its permissions before it can read the queue.
  depends_on = [aws_iam_role_policy.function]
}
