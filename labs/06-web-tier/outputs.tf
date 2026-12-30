output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per zone"
  value       = [for az in local.azs : aws_subnet.public[az].id]
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per zone"
  value       = [for az in local.azs : aws_subnet.private[az].id]
}

output "web_url" {
  description = "Address of the load balancer"
  value       = "http://${aws_lb.web.dns_name}"
}
