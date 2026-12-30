[← Module 2](02-first-resource.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 4 →](04-state.md)

# Module 3: The Terraform language, with EC2

You learn the language properly and use it to launch a web server that you can open in a browser.

**Finished code:** [labs/03-ec2-instance](../labs/03-ec2-instance) · **Cost:** about $0.02 an hour while the server runs

To follow along, make your own folder at the top of the repository:

```bash
mkdir -p practice/03-ec2-instance
cd practice/03-ec2-instance
```

Or run the finished version from `labs/03-ec2-instance`.

**Lectures**

- [3.1 How HCL is put together](#31-how-hcl-is-put-together)
- [3.2 Providers and versions](#32-providers-and-versions)
- [3.3 Launch a web server](#33-launch-a-web-server)
- [3.4 Input variables](#34-input-variables)
- [3.5 Locals and outputs](#35-locals-and-outputs)
- [3.6 Types, validation and secrets](#36-types-validation-and-secrets)

## 3.1 How HCL is put together

**New idea: reference.** Using a value from another block.

HCL is short for HashiCorp Configuration Language. Nearly everything is a **block**, with a type, labels and a body:

```hcl
resource "aws_s3_bucket" "first" {
  bucket_prefix = "my-first-terraform-"
}
```

A line such as `bucket_prefix = "..."` is an **argument**. Its value can be:

| Type | Example |
|---|---|
| Text (string) | `"t3.micro"` |
| Number | `10` |
| True or false (bool) | `true` |
| List | `["us-east-1a", "us-east-1b"]` |
| Map | `{ Name = "web", Owner = "Platform team" }` |

A **reference** has the form `type.name.attribute`:

```hcl
aws_s3_bucket.first.arn
```

It means: the ARN of the bucket I called `first`. An ARN is the full, unique name that AWS gives a resource. To place a value inside text, use `${ }`:

```hcl
Name = "web-${var.environment}"
```

Terraform reads every `.tf` file in the folder as one document. The file names don't matter to it, but people expect this pattern:

| File | Holds |
|---|---|
| `providers.tf` | Versions and providers |
| `variables.tf` | Inputs |
| `main.tf` | Resources |
| `outputs.tf` | Results |

Terraform does not look inside subfolders.

**Read more:** [Syntax](https://developer.hashicorp.com/terraform/language/syntax/configuration) · [References](https://developer.hashicorp.com/terraform/language/expressions/references) · [Style guide](https://developer.hashicorp.com/terraform/language/style)

## 3.2 Providers and versions

**New idea: version constraint.** The range of versions that you accept.

Create `providers.tf`:

```hcl
terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "tfcourse-ec2"
      ManagedBy = "terraform"
    }
  }
}
```

| Constraint | Allows |
|---|---|
| `= 6.75.0` | Only that version |
| `>= 6.75` | That version and anything newer, including 7 |
| `~> 6.75` | 6.75 and newer, but not 7 |
| `~> 6.75.0` | 6.75.0 and newer, but not 6.76 |

`default_tags` puts the same tags on every AWS resource that this provider creates.

The constraint is a range. The exact version is in `.terraform.lock.hcl`. To move to a newer version inside the range:

```bash
terraform init -upgrade
```

**Two Regions at once.** Give a second provider block an `alias`, and choose it in the resource. We don't need this in the project, but you will see it at work:

```hcl
provider "aws" {
  alias  = "europe"
  region = "eu-west-1"
}

resource "aws_s3_bucket" "backup" {
  provider      = aws.europe
  bucket_prefix = "backup-"
}
```

**Read more:** [Version constraints](https://developer.hashicorp.com/terraform/language/expressions/version-constraints) · [provider block](https://developer.hashicorp.com/terraform/language/block/provider) · [AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 3.3 Launch a web server

**New idea: data source.** Reading something that already exists.

A `resource` creates something. A `data` block only reads. Put these in `main.tf`.

**Find the newest Amazon Linux 2023 image, and the default network**

```hcl
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

data "aws_vpc" "default" {
  default = true
}
```

**A firewall that lets web traffic in**

```hcl
resource "aws_security_group" "web" {
  name_prefix = "${local.name}-web-"
  description = "Allow HTTP in"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
```

Ingress is traffic coming in, and egress is traffic going out. Port 22 stays closed, because we don't need SSH.

**The server**

```hcl
resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data_replace_on_change = true
  user_data                   = <<-EOT
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hello from Terraform (${var.environment})</h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOT

  root_block_device {
    volume_size = var.root_volume.size_gb
    encrypted   = var.root_volume.encrypted
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "${local.name}-web"
  }
}
```

- `user_data` is a script that runs the first time the server starts.
- `user_data_replace_on_change` builds a new server when you edit that script. Without it, an edit would do nothing to a running server.
- `http_tokens = "required"` turns on the safer way for programs to read the server's own details.

The variables and `local.name` don't exist yet. You add them in the next lectures, so don't run anything yet.

If you deleted your account's default network, create it again with `aws ec2 create-default-vpc`.

**Read more:** [data block](https://developer.hashicorp.com/terraform/language/block/data) · [aws_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) · [aws_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) · [Ingress rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule)

## 3.4 Input variables

**New idea: input variable.** A value supplied from outside.

Create `variables.tf`. Each variable is one block:

```hcl
variable "region" {
  description = "AWS Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}
```

Add `environment` and `root_volume` too. They are in lecture 3.6, and in the [finished file](../labs/03-ec2-instance/variables.tf). Use a variable by writing `var.` and its name. A variable with no `default` is required, and Terraform asks for it.

**Ways to set a value, from weakest to strongest**

| Order | Source | Example |
|---|---|---|
| 1 | Default | `default = "t3.micro"` |
| 2 | Environment variable | `export TF_VAR_instance_type=t3.small` |
| 3 | `terraform.tfvars`, loaded automatically | `instance_type = "t3.micro"` |
| 4 | Files ending in `.auto.tfvars` | `instance_type = "t3.micro"` |
| 5 | Command line | `-var="instance_type=t3.small"` or `-var-file=prod.tfvars` |

The default always loses, and the command line always wins.

**Try it.** This works in your folder once you have added `local.name` from lecture 3.5. The finished lab works now:

```bash
cd labs/03-ec2-instance        # from the top of the repository
terraform init
terraform plan                                      # 4 to add
terraform plan -var="instance_type=t3.small"        # same code, bigger server
```

**Read more:** [Input variables](https://developer.hashicorp.com/terraform/language/values/variables) · [variable block](https://developer.hashicorp.com/terraform/language/block/variable)

## 3.5 Locals and outputs

**New idea: output.** A value that your project gives back.

A **local** is a value that you work out once and use in many places. Put this at the top of `main.tf`:

```hcl
locals {
  name = "tfcourse-${var.environment}"
}
```

The block is `locals`, with an s. When you use it, it is `local.name`, without the s.

| Use a | When |
|---|---|
| Variable | The person who runs the project should be able to choose the value |
| Local | It is a detail that your code calculates |
| Output | The project should give the value back |

Create `outputs.tf`:

```hcl
output "instance_id" {
  description = "ID of the web server"
  value       = aws_instance.web.id
}

output "url" {
  description = "Open this in a browser"
  value       = "http://${aws_instance.web.public_dns}"
}
```

```bash
terraform apply
terraform output            # all outputs
terraform output -raw url   # only the value, useful in scripts
```

Open the URL. The server needs a minute or two to install nginx, so try again if the page doesn't load at once. Use `http`, not `https`.

**Try expressions in the console**

```bash
terraform console
```

```text
> local.name
"tfcourse-dev"
> upper(local.name)
"TFCOURSE-DEV"
> exit
```

**Read more:** [Locals](https://developer.hashicorp.com/terraform/language/values/locals) · [Outputs](https://developer.hashicorp.com/terraform/language/values/outputs) · [console](https://developer.hashicorp.com/terraform/cli/commands/console)

## 3.6 Types, validation and secrets

**New idea: validation rule.** Refusing bad input before AWS sees it.

**An object groups settings together.** `optional(bool, true)` means that you can leave the setting out, and then it is `true`:

```hcl
variable "root_volume" {
  description = "Settings for the root disk"
  type = object({
    size_gb   = number
    encrypted = optional(bool, true)
  })
  default = {
    size_gb = 10
  }
}
```

**A validation rule stops wrong values:**

```hcl
variable "environment" {
  description = "Environment name, used in resource names"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}
```

```bash
terraform plan -var="environment=production"
```

You should see `environment must be dev or prod.`

**Secrets**

```hcl
variable "db_password" {
  type      = string
  sensitive = true
}
```

| Setting | Hidden on screen | Kept out of state |
|---|---|---|
| `sensitive = true` | Yes | **No.** The value can still be in the state file as plain text. |
| `ephemeral = true` | Yes | Yes. It works only in certain places, such as provider settings and write-only arguments. |

Treat your state file as a secret. Module 11 shows how to keep a database password out of Terraform completely.

**Clean up**

```bash
terraform destroy
```

**Read more:** [Type constraints](https://developer.hashicorp.com/terraform/language/expressions/type-constraints) · [Validation](https://developer.hashicorp.com/terraform/language/validate) · [Sensitive data](https://developer.hashicorp.com/terraform/language/manage-sensitive-data)

---

[← Module 2](02-first-resource.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 4 →](04-state.md)
