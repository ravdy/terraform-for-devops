variable "name" { type = string }
variable "zones" { type = map(string) }
resource "aws_vpc" "shop" {
  cidr_block           = "10.42.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = var.name }
}
resource "aws_subnet" "public" {
  for_each          = var.zones
  vpc_id            = aws_vpc.shop.id
  availability_zone = each.value
  cidr_block        = cidrsubnet(aws_vpc.shop.cidr_block, 8, tonumber(each.key))
  tags              = { Name = "${var.name}-${each.key}" }
}
resource "aws_internet_gateway" "edge" { vpc_id = aws_vpc.shop.id }
resource "aws_route_table" "web" {
  vpc_id = aws_vpc.shop.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.edge.id
  }
}
resource "aws_route_table_association" "web" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.web.id
}
output "vpc_id" { value = aws_vpc.shop.id }
output "subnets" { value = { for k, v in aws_subnet.public : k => v.id } }
