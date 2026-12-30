variable "region" {
  description = "AWS Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "vpc_cidr" {
  description = "Address range for the VPC"
  type        = string
}

variable "az_count" {
  description = "How many Availability Zones to use"
  type        = number
  default     = 2
}

variable "single_nat_gateway" {
  description = "One shared NAT gateway instead of one per zone"
  type        = bool
}

variable "web_capacity" {
  description = "Size of the EC2 web tier"
  type = object({
    min     = number
    desired = number
    max     = number
  })
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for EKS"
  type        = string

  validation {
    condition     = can(regex("^1\\.[0-9]{2}$", var.kubernetes_version))
    error_message = "Use a minor version such as 1.36."
  }
}

variable "node_group" {
  description = "EKS worker node settings"
  type = object({
    instance_types = optional(list(string), ["t3.medium"])
    min            = optional(number, 2)
    desired        = optional(number, 2)
    max            = optional(number, 4)
  })
  default = {}
}

variable "cluster_admin_arns" {
  description = "IAM user or role ARNs that get kubectl admin access"
  type        = set(string)

  validation {
    condition     = length(var.cluster_admin_arns) > 0 && alltrue([for a in var.cluster_admin_arns : can(regex("^arn:aws:iam::[0-9]{12}:(user|role)/", a))])
    error_message = "Give at least one IAM user or role ARN, such as arn:aws:iam::111122223333:user/admin."
  }
}

variable "api_allowed_cidrs" {
  description = "Address ranges that can reach the Kubernetes API"
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.api_allowed_cidrs : can(cidrhost(c, 0))])
    error_message = "Every entry must be a CIDR block, such as 203.0.113.10/32."
  }
}

variable "domain_name" {
  description = "Domain with a certificate from capstone/domain. Leave null to use plain HTTP."
  type        = string
  default     = null
}

variable "cloudfront_only" {
  description = "Close the load balancer to everyone except CloudFront. Turn on after capstone/edge is running."
  type        = bool
  default     = false

  validation {
    condition     = !var.cloudfront_only || var.domain_name != null
    error_message = "cloudfront_only needs domain_name, because CloudFront connects over HTTPS."
  }
}

variable "shop_email" {
  description = "The shop team's address. It gets an email for every order. Leave null for no email."
  type        = string
  default     = null
}
