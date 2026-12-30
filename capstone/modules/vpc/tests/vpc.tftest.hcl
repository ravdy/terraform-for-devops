# Runs with a fake AWS provider: no account, no cost.
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
}

variables {
  name     = "test"
  vpc_cidr = "10.0.0.0/16"
}

run "dev_uses_one_nat_gateway" {
  command = plan

  variables {
    az_count           = 2
    single_nat_gateway = true
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1
    error_message = "Dev should have exactly one NAT gateway."
  }

  assert {
    condition     = aws_subnet.private["us-east-1a"].cidr_block == "10.0.128.0/20"
    error_message = "Private subnets should start at 10.0.128.0/20."
  }
}

run "database_subnets_do_not_overlap" {
  command = plan

  variables {
    az_count         = 3
    isolated_subnets = true
  }

  assert {
    condition     = aws_subnet.isolated["us-east-1a"].cidr_block == "10.0.192.0/20"
    error_message = "Isolated subnets should start at 10.0.192.0/20."
  }
}

run "no_isolated_subnets_unless_you_ask" {
  command = plan

  assert {
    condition     = length(aws_subnet.isolated) == 0 && length(aws_route_table.isolated) == 0
    error_message = "Projects that never asked for isolated subnets must not get any."
  }
}

run "prod_uses_one_nat_gateway_per_zone" {
  command = plan

  variables {
    az_count           = 3
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "Prod should have one NAT gateway in each zone."
  }
}

run "rejects_a_single_zone" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
