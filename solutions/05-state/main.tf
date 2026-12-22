resource "local_file" "home" {
  filename = "generated/index.html"
  content  = "<h1>Shop • release 1</h1>"
}
output "page" { value = local_file.home.filename }
moved {
  from = local_file.release
  to   = local_file.home
}
