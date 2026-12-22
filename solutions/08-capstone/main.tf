module "shop" {
  source   = "./modules/shop"
  stage    = "qa"
  services = { api = 8080, web = 8081, worker = 9090 }
}
output "files" { value = module.shop.files }
