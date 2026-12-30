variable "name" {
  description = "Prefix for resource names"
  type        = string

  validation {
    condition     = length(var.name) <= 28
    error_message = "name must be 28 characters or fewer, because load balancer names stop at 32."
  }
}

variable "title" {
  description = "Heading of the page. Leave null for a greeting with the name."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC to deploy into"
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets for the load balancer"
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Subnets for the web servers"
  type        = list(string)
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

variable "cloudfront_only" {
  description = "Accept traffic from CloudFront only, over HTTPS"
  type        = bool
  default     = false

  validation {
    condition     = !var.cloudfront_only || var.certificate_arn != null
    error_message = "cloudfront_only needs certificate_arn, because CloudFront connects over HTTPS."
  }
}
