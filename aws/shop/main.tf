variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Use your 12 digit sandbox account ID."
  }
}
variable "viewer" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.viewer)) && endswith(var.viewer, "/32")
    error_message = "Use one viewer IPv4 address with /32."
  }
}
variable "ami" { type = string }
variable "name" {
  type    = string
  default = "shop-dev"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,24}$", var.name))
    error_message = "Use a short lowercase name starting with a letter."
  }
}
variable "launch" {
  type    = bool
  default = false
}
provider "aws" {
  region              = "us-east-1"
  allowed_account_ids = [var.account_id]
  default_tags { tags = { Project = "TerraformCourse", Environment = var.name } }
}
data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "zone-type"
    values = ["availability-zone"]
  }
}
locals {
  zones = { for i, z in slice(sort(data.aws_availability_zones.available.names), 0, 2) : tostring(i + 1) => z }
}
module "network" {
  source = "./modules/network"
  name   = var.name
  zones  = local.zones
}
resource "aws_security_group" "web" {
  name_prefix = "${var.name}-"
  vpc_id      = module.network.vpc_id
  description = "Course HTTP viewer"
}
resource "aws_vpc_security_group_ingress_rule" "viewer" {
  security_group_id = aws_security_group.web.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = var.viewer
}
resource "aws_instance" "web" {
  depends_on                  = [module.network]
  count                       = var.launch ? 1 : 0
  ami                         = var.ami
  instance_type               = "t3.micro"
  subnet_id                   = module.network.subnets["1"]
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.web.id]
  user_data                   = templatefile("${path.module}/start.sh.tftpl", { name = var.name })
  user_data_replace_on_change = true
  metadata_options { http_tokens = "required" }
  credit_specification { cpu_credits = "standard" }
  root_block_device {
    volume_type           = "gp3"
    volume_size           = 8
    encrypted             = true
    delete_on_termination = true
  }
  tags = { Name = var.name }
}
output "url" { value = var.launch ? "http://${aws_instance.web[0].public_ip}/" : "disabled" }
output "vpc" { value = module.network.vpc_id }
output "server" { value = one(aws_instance.web[*].id) }
