variable "name" {
  description = "Prefix for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC to deploy into"
  type        = string
}

variable "subnet_ids" {
  description = "Isolated subnets in at least two zones"
  type        = list(string)
}

variable "allowed_security_group_ids" {
  description = "Security groups that may connect, as name => ID"
  type        = map(string)
}

variable "instance_class" {
  description = "RDS instance size"
  type        = string
  default     = "db.t4g.micro"
}

variable "multi_az" {
  description = "Keep a standby copy in a second zone"
  type        = bool
}

variable "backup_days" {
  description = "Days of automated backups to keep"
  type        = number

  validation {
    condition     = var.backup_days >= 1 && var.backup_days <= 35
    error_message = "Use 1 to 35 days. Zero would turn backups off."
  }
}

variable "protect" {
  description = "Refuse deletion, and take a final snapshot if it is ever deleted"
  type        = bool
}

variable "password_version" {
  description = "Raise this number to set a new password"
  type        = number
  default     = 1
}
