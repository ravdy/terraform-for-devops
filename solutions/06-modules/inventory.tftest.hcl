run "inventory" {
  command = plan
  assert {
    condition     = length(output.files) == 3 && output.files["api"] == "generated/dev-api.json"
    error_message = "Check the number of services and API path."
  }
}
