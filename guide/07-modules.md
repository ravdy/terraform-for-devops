[← Module 6](06-web-tier.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 8 →](08-environments-and-quality.md)

# Module 7: Modules

You turn your code into three reusable modules (network, web tier and bucket) and join them in a short project.

**Finished code:** the modules in [capstone/modules](../capstone/modules), and a project that joins them in [labs/07-modules](../labs/07-modules) · **Cost:** about $0.10 an hour while the lab runs

**Lectures**

- [7.1 Why modules exist](#71-why-modules-exist)
- [7.2 Turn the VPC into a module](#72-turn-the-vpc-into-a-module)
- [7.3 A safe-by-default S3 module](#73-a-safe-by-default-s3-module)
- [7.4 Connect modules together](#74-connect-modules-together)
- [7.5 Public modules and versions](#75-public-modules-and-versions)

## 7.1 Why modules exist

**New idea: module.** A reusable folder of Terraform code.

A module is like a function. Variables are its inputs, and outputs are its results. Every folder of Terraform code is a module. The folder where you run commands is the **root module**, and a folder that it uses is a **child module**.

```hcl
module "vpc" {
  source = "../modules/vpc"

  name               = local.name
  vpc_cidr           = var.vpc_cidr
  az_count           = var.az_count
  single_nat_gateway = var.single_nat_gateway
}
```

`source` says where the module lives. The other lines set its variables.

| Make a module when | Don't make one when |
|---|---|
| You need the same thing a second time | You are writing it for the first time |
| A group of resources always belongs together | It would wrap a single resource and pass every setting through |

**Read more:** [Modules](https://developer.hashicorp.com/terraform/language/modules) · [module block](https://developer.hashicorp.com/terraform/language/block/module)

## 7.2 Turn the VPC into a module

**New idea: refactoring.** Reorganizing code without rebuilding anything.

The finished module is in [capstone/modules/vpc](../capstone/modules/vpc). It differs from the lab 05 code in these ways:

1. **It has no provider block.** The project that calls the module decides the Region and account. The module only says which providers it needs, in `versions.tf`:

   ```hcl
   terraform {
     required_version = ">= 1.15"

     required_providers {
       aws = {
         source  = "hashicorp/aws"
         version = ">= 6.0"
       }
     }
   }
   ```

2. **`name` has no default,** so whoever uses the module has to choose one.
3. **It has no `region` variable.** It asks the provider with `data "aws_region" "current" {}`.
4. **It also has isolated subnets,** which module 11 uses for the database.

Outside a module, you can see only what it outputs:

```hcl
output "private_subnet_ids" {
  description = "Private subnet IDs, one per zone"
  value       = [for az in local.azs : aws_subnet.private[az].id]
  depends_on  = [aws_route.private_nat, aws_route_table_association.private]
}
```

**Moving a network that is already running.** Its address changes from `aws_vpc.this` to `module.vpc.aws_vpc.this`, so without help the plan would destroy it. Add one `moved` block for each resource. One block covers all the copies made by `for_each`:

```hcl
moved {
  from = aws_vpc.this
  to   = module.vpc.aws_vpc.this
}

moved {
  from = aws_subnet.private
  to   = module.vpc.aws_subnet.private
}
```

For the lab 05 network you need a block for each of these addresses:

```text
aws_vpc.this                          aws_eip.nat
aws_internet_gateway.this             aws_nat_gateway.this
aws_subnet.public                     aws_route_table.private
aws_subnet.private                    aws_route.private_nat
aws_route_table.public                aws_route_table_association.private
aws_route.public_internet             aws_vpc_endpoint.s3
aws_route_table_association.public
```

```bash
terraform init     # needed whenever you add a module
terraform plan     # keep adding blocks until it says "0 to destroy"
```

**Read more:** [Refactoring](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring) · [Providers in modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers) · [Module structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure)

## 7.3 A safe-by-default S3 module

**New idea: secure defaults.** The safe choice needs no effort.

The whole module is in [capstone/modules/s3-bucket](../capstone/modules/s3-bucket).

**Public access is always blocked.** There is no variable for it, so nobody can make a public bucket by accident:

```hcl
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

**Versioning is on unless you turn it off:**

```hcl
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.versioning ? "Enabled" : "Suspended"
  }
}
```

| Input | Default | What it does |
|---|---|---|
| `name_prefix` | none | Start of the bucket name. Lowercase letters, numbers and hyphens, and it must end with a hyphen. |
| `versioning` | `true` | Keeps old versions of files |
| `noncurrent_days` | `30` | Deletes old versions after this many days |
| `force_destroy` | `false` | Lets `terraform destroy` delete a bucket that still has files in it |

**Read more:** [aws_s3_bucket_public_access_block](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) · [aws_s3_bucket_lifecycle_configuration](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration)

## 7.4 Connect modules together

**New idea: module composition.** Passing one module's outputs to another.

This is the main part of [labs/07-modules/main.tf](../labs/07-modules/main.tf). `module.vpc.vpc_id` reads an output of the VPC module:

```hcl
module "web" {
  source = "../../capstone/modules/web"

  name               = local.name
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
}
```

The two modules know nothing about each other. The project passes the values between them, and the references also set the order.

**Run it**

```bash
cd labs/07-modules      # from the top of the repository
terraform init
terraform apply         # 43 to add
terraform output web_url
terraform state list    # every address starts with module.
```

Open the URL after a few minutes. Then clean up:

```bash
terraform destroy
```

The capstone joins the same modules in [capstone/infra/main.tf](../capstone/infra/main.tf), and adds a cluster, a database and an order queue.

- Keep it flat. The root module calls each module and passes the values between them.
- `Module not installed` means that you need to run `terraform init` again.

**Read more:** [Module composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition)

## 7.5 Public modules and versions

**New idea: version pinning.** Fixing which release of a module you use.

**From the Terraform Registry.** This is the best known VPC module:

```hcl
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = "my-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["us-east-1a", "us-east-1b"]
  public_subnets  = ["10.0.0.0/20", "10.0.16.0/20"]
  private_subnets = ["10.0.128.0/20", "10.0.144.0/20"]

  enable_nat_gateway = true
  single_nat_gateway = true
}
```

**From Git.** The double slash separates the repository from the folder inside it, and `ref` picks a tag:

```hcl
module "vpc" {
  source = "git::https://github.com/my-company/terraform-modules.git//vpc?ref=v1.4.0"
}
```

Always set a version. Otherwise a new release can change your infrastructure when you don't expect it.

**Before you use somebody else's module, ask:**

- Is it still maintained?
- Does it do more than you need?
- Have you read the code, or at least the plan? It runs with your permissions in your account.

**Read more:** [Module sources](https://developer.hashicorp.com/terraform/language/modules/sources) · [terraform-aws-modules/vpc](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest)

---

[← Module 6](06-web-tier.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 8 →](08-environments-and-quality.md)
