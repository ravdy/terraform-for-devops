environment        = "dev"
vpc_cidr           = "10.0.0.0/16"
az_count           = 2
single_nat_gateway = true
kubernetes_version = "1.36"

web_capacity = {
  min     = 2
  desired = 2
  max     = 4
}

# Replace both values with your own:
#   aws sts get-caller-identity --query Arn --output text
#   curl https://checkip.amazonaws.com
cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
api_allowed_cidrs  = ["203.0.113.10/32"]
