output "instance_id" {
  description = "ID of the web server"
  value       = aws_instance.web.id
}

output "url" {
  description = "Open this in a browser"
  value       = "http://${aws_instance.web.public_dns}"
}
