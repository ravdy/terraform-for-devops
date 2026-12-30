# Database module

A private PostgreSQL database. Its password is kept in Secrets Manager and never reaches the Terraform state.

Used in module 11 of the course.

## Example

```hcl
module "database" {
  source = "../modules/database"

  name                       = "tfcourse-dev"
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.isolated_subnet_ids
  allowed_security_group_ids = { eks = module.eks.cluster_security_group_id }
  multi_az                   = false
  backup_days                = 7
  protect                    = false
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name` | Yes | Prefix for resource names |
| `vpc_id` | Yes | VPC to deploy into |
| `subnet_ids` | Yes | Isolated subnets in at least two zones |
| `allowed_security_group_ids` | Yes | Security groups that may connect, as name => ID |
| `instance_class` | No | RDS instance size |
| `multi_az` | Yes | Keep a standby copy in a second zone |
| `backup_days` | Yes | Days of automated backups to keep |
| `protect` | Yes | Refuse deletion, and take a final snapshot if it is ever deleted |
| `password_version` | No | Raise this number to set a new password |

## Outputs

| Name | What it is |
|---|---|
| `connection` | Connection details. The password is not here, only the place it is kept. |
