mock_provider "aws" {}
run "private_https" {
  command = plan
  assert {
    condition     = aws_vpc_security_group_ingress_rule.web.cidr_ipv4 == "10.0.0.0/8" && aws_vpc_security_group_ingress_rule.web.from_port == 443 && aws_vpc_security_group_ingress_rule.web.to_port == 443 && aws_vpc_security_group_ingress_rule.web.ip_protocol == "tcp"
    error_message = "Allow only HTTPS from the training network."
  }
}
