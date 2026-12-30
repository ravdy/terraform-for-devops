variable "name_prefix" {
  description = "Start of the bucket name. AWS needs the full name to be unique, so Terraform adds a suffix."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,35}-$", var.name_prefix))
    error_message = "Use lowercase letters, numbers and hyphens, end with a hyphen, 37 characters at most."
  }
}

variable "versioning" {
  description = "Keep old versions of objects"
  type        = bool
  default     = true
}

variable "noncurrent_days" {
  description = "Days to keep old versions"
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete a bucket that still holds objects"
  type        = bool
  default     = false
}
