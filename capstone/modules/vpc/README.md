# VPC module

A network across several Availability Zones, with public and private subnets, NAT gateways and an S3 endpoint. Isolated subnets for databases are optional.

Used in modules 5, 7 and 11 of the course.

## Example

```hcl
module "vpc" {
  source = "../modules/vpc"

  name     = "tfcourse-dev"
  vpc_cidr = "10.0.0.0/16"
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name` | Yes | Prefix for resource names |
| `vpc_cidr` | No | Address range for the VPC |
| `az_count` | No | How many Availability Zones to use |
| `single_nat_gateway` | No | true = one shared NAT gateway (cheaper), false = one per zone |
| `isolated_subnets` | No | Also create subnets with no route to the internet, for databases |

## Outputs

| Name | What it is |
|---|---|
| `vpc_id` | ID of the VPC |
| `public_subnet_ids` | Public subnet IDs, one per zone |
| `private_subnet_ids` | Private subnet IDs, one per zone |
| `isolated_subnet_ids` | Isolated subnet IDs, one per zone, for databases. Empty unless isolated_subnets is true. |

## Test it

```bash
terraform init
terraform test      # needs no AWS account
```
