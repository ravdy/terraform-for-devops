variable "environment" {
  description = "Environment name"
  type        = string
}

variable "state_bucket" {
  description = "Bucket that holds the state of the other layers"
  type        = string
}

variable "domain_name" {
  description = "The domain from capstone/domain"
  type        = string
}

variable "alert_email" {
  description = "Who gets an email when an alarm fires"
  type        = string
}
