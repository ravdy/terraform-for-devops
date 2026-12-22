variable "stage" { type = string }
variable "services" { type = map(number) }
resource "local_file" "config" {
  for_each = var.services
  filename = "generated/${var.stage}-${each.key}.json"
  content  = jsonencode({ stage = var.stage, service = each.key, port = each.value })
}
output "files" { value = { for k, f in local_file.config : k => f.filename } }
output "ports" { value = var.services }
