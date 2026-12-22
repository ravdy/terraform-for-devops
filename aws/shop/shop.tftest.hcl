mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b"] }
  }
}
variables {
  launch     = false
  account_id = "123456789012"
  viewer     = "192.0.2.1/32"
  ami        = "ami-0123456789abcdef0"
}
run "network_only" {
  command = plan
  assert {
    condition     = length(aws_instance.web) == 0 && length(module.network.subnets) == 2
    error_message = "Start with two subnets and no servers."
  }
}
run "reject_world" {
  command = plan
  variables { viewer = "0.0.0.0/0" }
  expect_failures = [var.viewer]
}
run "launch" {
  command = plan
  variables { launch = true }
  assert {
    condition     = length(aws_instance.web) == 1 && aws_instance.web[0].metadata_options[0].http_tokens == "required" && aws_instance.web[0].root_block_device[0].encrypted && aws_vpc_security_group_ingress_rule.viewer.cidr_ipv4 == var.viewer && aws_vpc_security_group_ingress_rule.viewer.from_port == 80 && aws_vpc_security_group_ingress_rule.viewer.to_port == 80
    error_message = "Check server, disk, metadata and viewer access."
  }
}
