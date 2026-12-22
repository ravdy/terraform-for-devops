run "qa_release" {
  command = plan
  assert {
    condition     = output.files == { api = "generated/qa-api.json", web = "generated/qa-web.json", worker = "generated/qa-worker.json" }
    error_message = "Deploy exactly api, web and worker in QA."
  }
  assert {
    condition     = module.shop.ports == tomap({ api = 8080, web = 8081, worker = 9090 })
    error_message = "Check all three ports."
  }
}
