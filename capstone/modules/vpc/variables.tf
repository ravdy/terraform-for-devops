variable "name" {
  description = "Prefix for resource names"
  type        = string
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

variable "isolated_subnets" {
  description = "Also create subnets with no route to the internet, for databases"
  type        = bool
  default     = false
}
