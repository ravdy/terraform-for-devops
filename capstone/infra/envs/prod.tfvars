environment        = "prod"
vpc_cidr           = "10.1.0.0/16"
az_count           = 3
single_nat_gateway = false
kubernetes_version = "1.36"

web_capacity = {
  min     = 3
  desired = 3
  max     = 9
}

node_group = {
  instance_types = ["m7i.large"]
  min            = 3
  desired        = 3
  max            = 9
}

cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
api_allowed_cidrs  = ["203.0.113.10/32"]
