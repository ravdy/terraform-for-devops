# EKS cluster module

A Kubernetes cluster with managed nodes, add-ons and access for named people.

Used in module 9 of the course.

## Example

```hcl
module "eks" {
  source = "../modules/eks"

  name                 = "tfcourse-dev"
  kubernetes_version   = "1.36"
  subnet_ids           = module.vpc.private_subnet_ids
  public_access_cidrs  = ["203.0.113.10/32"]
  admin_principal_arns = ["arn:aws:iam::111122223333:user/admin"]
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name` | Yes | Cluster name |
| `kubernetes_version` | Yes | Kubernetes minor version, such as 1.36 |
| `subnet_ids` | Yes | Private subnets for the control plane interfaces and the nodes |
| `public_access_cidrs` | Yes | Address ranges that can reach the Kubernetes API from the internet |
| `admin_principal_arns` | Yes | IAM user or role ARNs that get full admin access to the cluster |
| `node_group` | No | Worker node settings |

## Outputs

| Name | What it is |
|---|---|
| `cluster_name` | Name of the EKS cluster |
| `cluster_security_group_id` | Security group shared by the nodes and their pods |
