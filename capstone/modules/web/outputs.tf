output "url" {
  description = "Address of the load balancer"
  value       = "http://${aws_lb.web.dns_name}"
}

output "load_balancer" {
  description = "Load balancer details for DNS records and alarms"
  value = {
    dns_name                = aws_lb.web.dns_name
    arn_suffix              = aws_lb.web.arn_suffix
    target_group_arn_suffix = aws_lb_target_group.web.arn_suffix
  }
}
