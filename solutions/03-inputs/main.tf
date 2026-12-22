variable "stage" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "qa"], var.stage)
    error_message = "Choose dev or qa."
  }
}
variable "replicas" {
  type    = number
  default = 1
  validation {
    condition     = var.replicas >= 1 && var.replicas <= 4 && floor(var.replicas) == var.replicas
    error_message = "Use one to four whole replicas."
  }
}
locals { name = "shop-${var.stage}" }
resource "local_file" "config" {
  filename = "generated/${local.name}.json"
  content  = jsonencode({ name = local.name, replicas = var.replicas })
}
output "name" { value = local.name }
