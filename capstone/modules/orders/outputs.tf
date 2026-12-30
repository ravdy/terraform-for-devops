output "queue" {
  description = "Send new orders here"
  value = {
    url = aws_sqs_queue.orders.url
    arn = aws_sqs_queue.orders.arn
  }
}

output "failed_queue" {
  description = "Orders that failed too many times"
  value = {
    name = aws_sqs_queue.failed_orders.name
    url  = aws_sqs_queue.failed_orders.url
    arn  = aws_sqs_queue.failed_orders.arn
  }
}

output "function_name" {
  description = "Name of the function that writes receipts"
  value       = aws_lambda_function.receipts.function_name
}
