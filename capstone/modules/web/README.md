# Web tier module

A load balancer, and an Auto Scaling group of EC2 servers behind it.

Used in modules 6 and 7 of the course.

## Example

```hcl
module "web" {
  source = "../modules/web"

  name               = "tfcourse-dev"
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name` | Yes | Prefix for resource names |
| `title` | No | Heading of the page. Leave null for a greeting with the name. |
| `vpc_id` | Yes | VPC to deploy into |
| `public_subnet_ids` | Yes | Subnets for the load balancer |
| `private_subnet_ids` | Yes | Subnets for the web servers |
| `instance_type` | No | EC2 instance type for the web servers |
| `capacity` | No | Auto Scaling group size |
| `certificate_arn` | No | ACM certificate ARN. Leave null to serve plain HTTP. |
| `cloudfront_only` | No | Accept traffic from CloudFront only, over HTTPS |

## Outputs

| Name | What it is |
|---|---|
| `url` | Address of the load balancer |
| `load_balancer` | Load balancer details for DNS records and alarms |
