module "shop" {
  source   = "./modules/shop"
  stage    = "dev"
  services = { api = 8080, web = 8081 }
}
output "files" { value = module.shop.files }
