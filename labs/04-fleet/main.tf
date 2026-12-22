variable "services" {
  type = map(object({ port = number, enabled = bool }))
  default = {
    api    = { port = 8080, enabled = true }
    web    = { port = 8081, enabled = true }
    worker = { port = 8082, enabled = false }
  }
}
locals {
  active = { for k, v in var.services : k => v if v.enabled }
}
resource "local_file" "service" {
  for_each = local.active
  filename = "generated/${each.key}.json"
  content  = jsonencode({ port = each.value.port })
}
resource "local_file" "catalog" {
  filename = "generated/catalog.txt"
  content  = join("\n", [for f in local_file.service : f.filename])
}
output "active" { value = keys(local.active) }
