variable "region" {
  description = "AWS Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name, used in resource names"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "server" {
  description = "Settings for the web server"
  type = object({
    instance_type = string
    disk_gb       = number
    encrypted     = bool
  })
  default = {
    instance_type = "t3.micro"
    disk_gb       = 10
    encrypted     = true
  }

  validation {
    condition     = contains(["t3.micro", "t3.small"], var.server.instance_type)
    error_message = "Use t3.micro or t3.small in this course."
  }
}
