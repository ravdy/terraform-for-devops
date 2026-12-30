variable "region" {
  description = "AWS Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Prefix for resource names"
  type        = string
  default     = "tfcourse-dev"
}

variable "vpc_cidr" {
  description = "Address range for the VPC"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block, such as 10.0.0.0/16."
  }
}

variable "az_count" {
  description = "How many Availability Zones to use"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "Use 2 or 3 Availability Zones."
  }
}

variable "single_nat_gateway" {
  description = "true = one shared NAT gateway (cheaper), false = one per zone"
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "EC2 instance type for the web servers"
  type        = string
  default     = "t3.micro"
}

variable "capacity" {
  description = "Auto Scaling group size"
  type = object({
    min     = number
    desired = number
    max     = number
  })
  default = {
    min     = 2
    desired = 2
    max     = 4
  }

  validation {
    condition     = var.capacity.min <= var.capacity.desired && var.capacity.desired <= var.capacity.max
    error_message = "capacity must satisfy min <= desired <= max."
  }
}

variable "certificate_arn" {
  description = "ACM certificate ARN. Leave null to serve plain HTTP."
  type        = string
  default     = null
}
