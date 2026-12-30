variable "name" {
  description = "Prefix for resource names"
  type        = string
}

variable "receipts_bucket" {
  description = "Bucket that receives the receipts"
  type = object({
    name = string
    arn  = string
  })
}

variable "shop_email" {
  description = "The shop team's address. It gets an email for every order. Leave null for no email."
  type        = string
  default     = null
}

variable "max_attempts" {
  description = "How many times to try an order before it moves to the failed queue"
  type        = number
  default     = 3

  validation {
    condition     = var.max_attempts >= 1 && var.max_attempts <= 10
    error_message = "Use 1 to 10 attempts."
  }
}

variable "trigger_version" {
  description = "Raise this number to rebuild the link between the queue and the function"
  type        = number
  default     = 1
}
