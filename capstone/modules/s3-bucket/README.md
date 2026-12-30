# S3 bucket module

A private bucket with versioning. Public access is always blocked, and there is no input to change that.

Used in module 7 of the course.

## Example

```hcl
module "s3_bucket" {
  source = "../modules/s3-bucket"

  name_prefix = "tfcourse-dev-site-"
}
```

## Inputs

| Name | Required | What it does |
|---|---|---|
| `name_prefix` | Yes | Start of the bucket name. AWS needs the full name to be unique, so Terraform adds a suffix. |
| `versioning` | No | Keep old versions of objects |
| `noncurrent_days` | No | Days to keep old versions |
| `force_destroy` | No | Allow terraform destroy to delete a bucket that still holds objects |

## Outputs

| Name | What it is |
|---|---|
| `name` | Bucket name |
| `arn` | Bucket ARN |

## Test it

```bash
terraform init
terraform test      # needs no AWS account
```
