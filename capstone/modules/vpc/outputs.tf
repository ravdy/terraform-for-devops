output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per zone"
  value       = [for az in local.azs : aws_subnet.public[az].id]
  depends_on  = [aws_route.public_internet, aws_route_table_association.public]
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per zone"
  value       = [for az in local.azs : aws_subnet.private[az].id]
  depends_on  = [aws_route.private_nat, aws_route_table_association.private]
}

output "isolated_subnet_ids" {
  description = "Isolated subnet IDs, one per zone, for databases. Empty unless isolated_subnets is true."
  value       = [for s in aws_subnet.isolated : s.id]
}
