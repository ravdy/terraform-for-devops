variable "region" {
  description = "AWS Region of the cluster"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "state_bucket" {
  description = "Bucket that holds the infra state"
  type        = string
}

variable "app_replicas" {
  description = "How many copies of the app to run"
  type        = number
  default     = 2
}

variable "api_image_tag" {
  description = "Tag of the API image in ECR. Leave null until you have pushed one."
  type        = string
  default     = null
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
