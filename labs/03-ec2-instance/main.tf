locals {
  name = "tfcourse-${var.environment}"
}

# Look up the newest Amazon Linux 2023 image instead of hard-coding an ID.
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "web" {
  name_prefix = "${local.name}-web-"
  description = "Allow HTTP in"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data_replace_on_change = true
  user_data                   = <<-EOT
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hello from Terraform (${var.environment})</h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOT

  root_block_device {
    volume_size = var.root_volume.size_gb
    encrypted   = var.root_volume.encrypted
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "${local.name}-web"
  }
}
