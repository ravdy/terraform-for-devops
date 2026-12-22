resource "local_file" "release" {
  filename = "generated/index.html"
  content  = "<h1>Shop • release 2</h1>"
}
output "page" { value = local_file.release.filename }
