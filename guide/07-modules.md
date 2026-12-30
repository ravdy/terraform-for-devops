[← Module 6](06-control-changes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 8 →](08-environments-and-quality.md)

# Module 7: Modules

You turn your code into reusable modules, and build a whole environment from a few lines.

**Finished code:** the modules in [capstone/modules](../capstone/modules), and a project that joins them in [labs/07-modules](../labs/07-modules) · **Cost:** about $0.10 an hour while a lab runs

**Lectures**

- [7.1 Your first module](#71-your-first-module)
- [7.2 Move code into a module](#72-move-code-into-a-module)
- [7.3 Design a good interface](#73-design-a-good-interface)
- [7.4 Connect modules](#74-connect-modules)
- [7.5 One module, many times](#75-one-module-many-times)
- [7.6 Use public modules safely](#76-use-public-modules-safely)
- [7.7 Recap and practice](#77-recap-and-practice)

## 7.1 Your first module

**New terms**

- **Module:** a folder of Terraform code that you can use again.
- **Root module:** the folder in which you run the commands.

Your network works. Now a second team wants the same one. You could copy 140 lines to them. Then you find a mistake, and have to repair it in two places. A module is one copy that both of you use.

A module is like a coffee machine. You put in water and beans (the inputs), you get coffee (the output), and you don't have to know what happens inside.

| In a module | Is |
|---|---|
| Variables | The inputs |
| Resources | The work inside |
| Outputs | What comes back |

**Step 1. Make the module.** Use your network from module 5, or the finished lab:

```bash
mkdir -p practice/07-modules/modules/vpc      # from the top of the repository
cp labs/05-network/{network,variables,outputs}.tf practice/07-modules/modules/vpc/
cd practice/07-modules
```

**Step 2. Say what it needs.** Create `modules/vpc/versions.tf`:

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

A module has **no provider block**. The project that uses it decides the account and the Region. The versions are wide here, because the root module sets the exact range.

**Step 3. Let it find the Region by itself.** Delete the variable `region` from `modules/vpc/variables.tf`. In `network.tf`, ask the provider instead:

```hcl
data "aws_region" "current" {}
```

```hcl
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
```

Also delete the `default` line of the variable `name`. Whoever uses the module has to choose a name.

**Step 4. Use it.** Copy `labs/07-modules/providers.tf` to `practice/07-modules`, and create `main.tf` next to it:

```hcl
module "vpc" {
  source = "./modules/vpc"

  name = "tfcourse-dev"
}
```

`source` says where the module is. The other lines are its inputs.

```bash
terraform init      # needed whenever you add a module
terraform plan      # 19 to add
```

Every address now starts with `module.vpc`, such as `module.vpc.aws_vpc.this`.

**Make a module when** you need something a second time, or when a group of resources always belongs together. **Don't make one** that only wraps a single resource and passes every setting through.

**If you see** `Module not installed`, run `terraform init` again.

**Read more:** [Modules](https://developer.hashicorp.com/terraform/language/modules) · [Providers in modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers)

## 7.2 Move code into a module

**New term: refactoring.** Reorganizing code without changing what it builds.

In the last lecture nothing was running yet. At work, the network is live and full of customers. If you move its code into a module, its address changes from `aws_vpc.this` to `module.vpc.aws_vpc.this`. What does Terraform think? The old network is gone, and a new one appeared.

You know the answer from lecture 4.6: `moved` blocks.

**Step 1. Start with a running network**

```bash
cd practice/05-network      # from the top of the repository
terraform apply             # 19 to add
```

**Step 2. Move the code.** In this folder, replace `network.tf` with a call to your module. Delete `outputs.tf` too:

```bash
rm network.tf outputs.tf
```

Create `main.tf`:

```hcl
module "vpc" {
  source = "../07-modules/modules/vpc"

  name = var.name
}
```

```bash
terraform init
terraform plan              # 19 to add, 19 to destroy. Don't apply!
```

**Step 3. Tell Terraform what moved.** Create `moved.tf`, with one block for each resource. One block covers all the copies made by `for_each`:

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

You need a block for each of these:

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
terraform plan              # keep adding blocks until it says 0 to add, 0 to destroy
terraform apply
```

**This is the proof of a good refactoring:** new addresses, and zero changes in AWS.

Clean up with `terraform destroy`.

**Read more:** [Refactoring](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring)

## 7.3 Design a good interface

**New term: module interface.** The inputs and outputs that other people see.

A coffee machine with fifty buttons is hard to use. One with a single button may not make what you want. When you design a module, the question is: which buttons does it need?

Look at the [S3 bucket module](../capstone/modules/s3-bucket). It follows three rules.

**Rule 1. The safe choice needs no effort.** Public access is always blocked. There is no input for it, so nobody can make a public bucket by accident:

```hcl
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
```

**Rule 2. Few inputs, with good defaults.** Only one of the four is required:

| Input | Default | What it does |
|---|---|---|
| `name_prefix` | none | Start of the bucket name |
| `versioning` | `true` | Keeps old versions of files |
| `noncurrent_days` | `30` | Deletes old versions after this many days |
| `force_destroy` | `false` | Lets `terraform destroy` delete a bucket that still has files in it |

**Rule 3. Useful outputs.** Whoever uses the bucket needs its name and its ARN, so the module gives both back:

```hcl
output "arn" {
  description = "Bucket ARN"
  value       = aws_s3_bucket.this.arn
}
```

**Try it.** Add this to `practice/07-modules/main.tf`, and read the plan:

```hcl
module "logs" {
  source = "../../capstone/modules/s3-bucket"

  name_prefix = "tfcourse-logs-"
}
```

```bash
terraform init
terraform plan      # two lines of input, and four resources for the bucket
```

Now try the name `Tfcourse Logs`. The module refuses it before AWS does, with a validation rule as in lecture 3.8.

**Read more:** [Creating modules](https://developer.hashicorp.com/terraform/language/modules/develop) · [Public access block](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block)

## 7.4 Connect modules

**New term: module composition.** Passing the outputs of one module to the inputs of the next.

The web servers need the subnets that the network creates. But the web module knows nothing about the network module, and that is good. The root module connects them, like the pipes between machines in a factory.

This is the main part of [labs/07-modules/main.tf](../labs/07-modules/main.tf):

```hcl
module "web" {
  source = "../../capstone/modules/web"

  name               = local.name
  vpc_id             = module.vpc.vpc_id
  public_subnet_ids  = module.vpc.public_subnet_ids
  private_subnet_ids = module.vpc.private_subnet_ids
}
```

`module.vpc.vpc_id` is the output `vpc_id` of the module that I called `vpc`. It is a reference, so it also sets the order: network first, servers second.

**Run it**

```bash
cd labs/07-modules      # from the top of the repository
terraform init
terraform apply         # 42 to add
terraform output web_url
terraform state list    # every address starts with module.
```

Open the URL after a few minutes.

**You can see only what a module outputs.** `module.vpc.aws_vpc.this.id` doesn't work, even though the VPC is there. If you need a value, add an output to the module.

**Keep it flat.** The root module calls each module, and passes the values between them. Modules that call modules that call modules are hard to follow.

**Read more:** [Module composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition)

## 7.5 One module, many times

**New term: module for_each.** Several copies of a whole module from one block.

The store needs a bucket for its web pages, and another one for receipts. Same module, different names. You know `for_each` for resources from lecture 5.3. It works for modules too:

```hcl
module "bucket" {
  source   = "../../capstone/modules/s3-bucket"
  for_each = toset(["site", "receipts"])

  name_prefix   = "${local.name}-${each.key}-"
  force_destroy = true
}
```

It is in the lab that you started in the last lecture. Look at the addresses:

```bash
terraform state list | grep bucket
```

```text
module.bucket["receipts"].aws_s3_bucket.this
module.bucket["site"].aws_s3_bucket.this
```

To use one of them, name it: `module.bucket["site"].arn`. To give all the names back, use a `for` expression, as in [outputs.tf](../labs/07-modules/outputs.tf):

```hcl
output "buckets" {
  description = "Name of each bucket"
  value       = { for key, bucket in module.bucket : key => bucket.name }
}
```

**Try it.** Add `"logs"` to the set, and plan. Exactly one bucket with its settings is added, and nothing else changes.

Then clean up:

```bash
terraform destroy
```

**Read more:** [Module blocks](https://developer.hashicorp.com/terraform/language/block/module) · [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each)

## 7.6 Use public modules safely

**New terms**

- **Module source:** where Terraform gets a module from: a folder, the Registry or Git.
- **Terraform Registry:** the public library of modules and providers.

Somebody has probably built it before you. The best known VPC module has been downloaded many millions of times. Should you use it? Often yes, but treat it like any code from a stranger that runs with your permissions.

**From the Registry**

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

**Try it** in a new folder, `practice/07-public-module`, with the provider file from `labs/07-modules`. Plan only, and compare it with your own module:

```bash
terraform init
terraform plan
```

**From Git.** The double slash separates the repository from the folder inside it, and `ref` picks a tag:

```hcl
module "vpc" {
  source = "git::https://github.com/my-company/terraform-modules.git//vpc?ref=v1.4.0"
}
```

**Always pin the version.** Otherwise a new release can change your infrastructure when you don't expect it. The lock file from lecture 3.2 covers providers only, not modules.

**Before you use somebody else's module, ask:**

- Is it still maintained?
- Does it do more than you need?
- Have you read the code, or at least the plan?

**Read more:** [Module sources](https://developer.hashicorp.com/terraform/language/modules/configuration) · [terraform-aws-modules/vpc](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws/latest)

## 7.7 Recap and practice

**What you learned**

- A module has inputs, resources and outputs, and no provider block.
- `moved` blocks let you reorganize running infrastructure.
- A good interface has safe defaults, few inputs and useful outputs.
- The root module connects the others, and `for_each` makes several copies.
- Pin the version of every module that isn't in your own folder.

**Your turn.** Write a small security group module, and use it twice:

1. Create `practice/07-modules/modules/security-group`. It takes `name`, `vpc_id` and `allowed_ports`, a map such as `{ http = 80 }`.
2. It creates one security group, and one ingress rule for each port, open to `10.0.0.0/8` only.
3. It outputs the ID of the group.
4. Call it twice from `practice/07-modules/main.tf`: once for a web server with ports 80 and 443, and once for a database with port 5432.
5. Run a plan. You are done when it shows two groups and three rules, on top of what was there before.

<details>
<summary>The heart of the module</summary>

```hcl
resource "aws_security_group" "this" {
  name_prefix = "${var.name}-"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = var.allowed_ports

  security_group_id = aws_security_group.this.id
  description       = each.key
  cidr_ipv4         = "10.0.0.0/8"
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
}
```

The type of `allowed_ports` is `map(number)`.

</details>

**Next:** in module 8 the same modules build a development and a production environment.

---

[← Module 6](06-control-changes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 8 →](08-environments-and-quality.md)
