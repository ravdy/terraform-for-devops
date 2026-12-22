provider "aws" { region = "us-east-1" }
resource "aws_security_group" "web" {
  name   = "shop-web"
  vpc_id = "vpc-0123456789abcdef0"
  tags   = { Project = "shop" }
}
resource "aws_vpc_security_group_ingress_rule" "web" {
  security_group_id = aws_security_group.web.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "10.0.0.0/8"
}
