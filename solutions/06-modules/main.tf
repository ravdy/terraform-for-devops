module "shop" {
  source   = "./modules/shop"
  stage    = "dev"
  services = { api = 8080, web = 8081, search = 8082 }
}
output "files" { value = module.shop.files }
