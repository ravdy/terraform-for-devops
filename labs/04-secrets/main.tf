terraform {
  required_version = "~> 1.17"

  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

# Hidden on screen, but still stored in the state as plain text.
variable "api_token" {
  description = "A made-up token. Never use a real one here."
  type        = string
  sensitive   = true
}

resource "local_file" "config" {
  filename = "app.conf"
  content  = "token=${var.api_token}"
}

# Made again on every run, and never stored in the state or in a plan.
ephemeral "random_password" "db" {
  length = 20
}
