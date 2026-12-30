[← Module 2](02-first-resource.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 4 →](04-state.md)

# Module 3: The Terraform language

You learn the language step by step, while you build one web server and improve it in every lecture.

**Finished code:** [labs/03-ec2-instance](../labs/03-ec2-instance) · **Cost:** about $0.02 an hour while the server runs

Work in your own folder:

```bash
mkdir -p practice/03-ec2-instance      # from the top of the repository
cd practice/03-ec2-instance
```

> Run `terraform destroy` when you stop for the day. Your code stays, so `terraform apply` brings the server back.

**Lectures**

- [3.1 Connect blocks with references](#31-connect-blocks-with-references)
- [3.2 Pin your versions](#32-pin-your-versions)
- [3.3 Read what already exists](#33-read-what-already-exists)
- [3.4 Input variables](#34-input-variables)
- [3.5 Name a value once with locals](#35-name-a-value-once-with-locals)
- [3.6 Show results with outputs](#36-show-results-with-outputs)
- [3.7 Describe inputs with types](#37-describe-inputs-with-types)
- [3.8 Refuse bad input](#38-refuse-bad-input)
- [3.9 Recap and practice](#39-recap-and-practice)

## 3.1 Connect blocks with references

**New terms**

- **Reference:** using a value from another block.
- **Expression:** anything that Terraform works out to get a value. A reference is one kind.

A server needs a firewall, and the firewall gets its ID only when AWS creates it. So how do you write that ID in your code? You don't. You point to it.

**Step 1. Find an image.** Every server starts from an image, called an AMI. Ask AWS for the newest Amazon Linux 2023 image, and copy the answer:

```bash
aws ssm get-parameter --region us-east-1 --query Parameter.Value --output text \
  --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64
```

**Step 2. Write the code.** Create `main.tf`, and put your image ID in the `ami` line:

```hcl
provider "aws" {
  region = "us-east-1"
}

resource "aws_security_group" "web" {
  name_prefix = "tfcourse-web-"
  description = "Allow HTTP in"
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

resource "aws_instance" "web" {
  ami                    = "ami-PASTE_YOUR_IMAGE_ID"
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data_replace_on_change = true
  user_data                   = <<-EOT
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hello from Terraform</h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOT

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "tfcourse-web"
  }
}
```

**How to read a reference:** `aws_security_group.web.id` is the type, the name and the attribute. In plain words: the ID of the security group that I called `web`.

What the rest does:

- A security group is a firewall. Ingress is traffic coming in, and egress is traffic going out. Port 22 stays closed, because we don't need SSH.
- `user_data` is a script that runs the first time the server starts. The text between `<<-EOT` and `EOT` can have many lines.
- `user_data_replace_on_change` builds a new server when you edit that script. Without it, a running server would never see your edit.
- `http_tokens = "required"` turns on the safer way for programs to read the server's own details.

**The kinds of values you can write**

| Type | Example |
|---|---|
| Text (string) | `"t3.micro"` |
| Number | `10` |
| True or false (bool) | `true` |
| List | `["us-east-1a", "us-east-1b"]` |
| Map | `{ Name = "web", Owner = "Platform team" }` |

`vpc_security_group_ids` takes a list, so the reference is inside `[ ]`.

**Step 3. Run it**

```bash
terraform init
terraform apply       # 4 to add
```

Look at the order. The security group comes first, because the others refer to it.

If AWS answers `No default VPC`, somebody deleted your account's default network. Create it again with `aws ec2 create-default-vpc`.

**Read more:** [References](https://developer.hashicorp.com/terraform/language/expressions/references) · [Types and values](https://developer.hashicorp.com/terraform/language/expressions/types) · [aws_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/instance) · [Ingress rule](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule)

## 3.2 Pin your versions

**New terms**

- **Version constraint:** the range of versions that your project accepts.
- **Lock file:** the file that records the exact version that was chosen.

Your code works today. Next year a colleague runs it, gets a newer AWS provider, and it breaks. Nobody changed the code. You prevent that by saying which versions you accept.

Create `providers.tf`, and move the provider block from `main.tf` into it:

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
  region = "us-east-1"
}
```

| Constraint | Allows |
|---|---|
| `= 6.75.0` | Only that version |
| `>= 6.75` | That version and anything newer, including 7 |
| `~> 6.75` | 6.75 and newer, but not 7 |
| `~> 6.75.0` | 6.75.0 and newer, but not 6.76 |

`required_version` does the same for Terraform itself.

**The constraint is a range. The lock file holds the exact answer.** Look at it:

```bash
terraform init
cat .terraform.lock.hcl
```

Put `.terraform.lock.hcl` in Git, so that your whole team gets the same provider. To move to a newer version inside your range:

```bash
terraform init -upgrade
```

Terraform reads every `.tf` file in the folder as one document, so moving a block to another file changes nothing. People expect these names:

| File | Holds |
|---|---|
| `providers.tf` | Versions and providers |
| `variables.tf` | Inputs |
| `main.tf` | Resources |
| `outputs.tf` | Results |

Terraform doesn't look inside subfolders.

**If something fails:** `locked provider ... does not match configured version constraint` means that the lock file and your range disagree. Run `terraform init -upgrade`.

**Read more:** [Version constraints](https://developer.hashicorp.com/terraform/language/expressions/version-constraints) · [Lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock) · [Style guide](https://developer.hashicorp.com/terraform/language/style)

## 3.3 Read what already exists

**New term: data source.** A block that looks something up, and creates nothing.

You copied an image ID by hand. It is out of date as soon as Amazon releases a new image, and it is wrong in every other Region. Let Terraform look it up instead.

Add this to `main.tf`:

```hcl
# Look up the newest Amazon Linux 2023 image instead of hard-coding an ID.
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

Use both. In the server:

```hcl
  ami                    = data.aws_ami.al2023.id
```

In the security group:

```hcl
  vpc_id      = data.aws_vpc.default.id
```

| | `resource` | `data` |
|---|---|---|
| What it does | Creates and manages something | Only reads |
| If you delete the block | Terraform destroys the thing | Nothing happens to the thing |
| How you refer to it | `aws_instance.web.id` | `data.aws_ami.al2023.id` |

```bash
terraform plan
```

You should see the data sources being read first. The plan says `No changes` if your copied image is still the newest one.

**Good to know:** when Amazon releases a new image, the next plan wants to replace the server. That is fine for this lab. In module 6 you learn to do it without downtime.

**Read more:** [data block](https://developer.hashicorp.com/terraform/language/block/data) · [aws_ami](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ami) · [aws_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc)

## 3.4 Input variables

**New terms**

- **Input variable:** a value that comes from outside the code.
- **`.tfvars` file:** a file that holds the values.
- **Precedence:** which value wins when there are several.

You need the same server for production, only bigger. You could copy the folder and edit it. Then you would have two copies to repair every time you find a mistake. A variable keeps one copy of the code, and lets the values differ.

**Step 1. Declare them.** Create `variables.tf`:

```hcl
variable "region" {
  description = "AWS Region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name, used in resource names"
  type        = string
  default     = "dev"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}
```

**Step 2. Use them** by writing `var.` and the name. In `providers.tf`:

```hcl
  region = var.region
```

In `main.tf`, in the server:

```hcl
  instance_type          = var.instance_type
```

To put a value inside text, use `${ }`. Change the line in the script:

```hcl
    echo "<h1>Hello from Terraform (${var.environment})</h1>" > /usr/share/nginx/html/index.html
```

**Step 3. Set a value from outside**

```bash
terraform plan                                     # the default, t3.micro
terraform plan -var="instance_type=t3.small"       # same code, bigger server
```

Or keep the values in a file called `terraform.tfvars`, which Terraform loads by itself:

```hcl
environment   = "dev"
instance_type = "t3.micro"
```

**Who wins, from weakest to strongest?**

| Order | Source | Example |
|---|---|---|
| 1 | Default | `default = "t3.micro"` |
| 2 | Environment variable | `export TF_VAR_instance_type=t3.small` |
| 3 | `terraform.tfvars` | `instance_type = "t3.micro"` |
| 4 | Files ending in `.auto.tfvars` | `instance_type = "t3.micro"` |
| 5 | Command line | `-var="..."` or `-var-file=prod.tfvars` |

The default always loses, and the command line always wins. A variable with no default is required, so Terraform asks for it.

**Read more:** [Input variables](https://developer.hashicorp.com/terraform/language/values/variables) · [variable block](https://developer.hashicorp.com/terraform/language/block/variable)

## 3.5 Name a value once with locals

**New terms**

- **Local value:** a name for a value that your code works out.
- **Default tags:** tags that the provider puts on everything it creates.

The names in your code say `tfcourse-web`. If you build dev and prod in the same account, you can't tell them apart. The environment belongs in every name, but you don't want to write it ten times.

Put this at the top of `main.tf`:

```hcl
locals {
  name = "tfcourse-${var.environment}"
}
```

Use it in the security group and in the server's tags:

```hcl
  name_prefix = "${local.name}-web-"
```

```hcl
    Name = "${local.name}-web"
```

The block is `locals`, with an s. When you use it, it is `local.name`, without the s.

| Use a | When |
|---|---|
| Variable | The person who runs the project should choose the value |
| Local | Your code works the value out |

**Tags have the same problem.** Every resource should say which project it belongs to. Write it once, in the provider block:

```hcl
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

```bash
terraform plan
```

Read it with the order from lecture 2.3. The server is replaced, because its script changed. The security group is replaced too, because AWS can't rename one.

Terraform would try to delete the old group while the server still uses it, and AWS refuses that. In this lab, take the simple way and start fresh:

```bash
terraform destroy
terraform apply
```

In real life you can't switch everything off to rename a firewall. Lecture 6.5 shows how to replace things without downtime.

**Read more:** [Local values](https://developer.hashicorp.com/terraform/language/values/locals) · [Default tags](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#default_tags-configuration-block)

## 3.6 Show results with outputs

**New term: output.** A value that your project gives back.

The server is running. What is its address? You could search for it in the console. Or your project could tell you.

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
terraform output url        # one of them
```

Open the URL. You should see `Hello from Terraform (dev)`. The server needs a minute or two to install nginx, so try again if the page doesn't load at once. Use `http`, not `https`.

Outputs are more than a message on the screen. They are how one project gives values to another, and how a module gives values to its caller. You use both later.

**Read more:** [Outputs](https://developer.hashicorp.com/terraform/language/values/outputs) · [output command](https://developer.hashicorp.com/terraform/cli/commands/output)

## 3.7 Describe inputs with types

**New terms**

- **Type constraint:** the shape that a value must have.
- **Object:** a group of named settings, each with its own type.

The server needs a size, a disk and encryption. That could be three variables, and with ten settings it would be ten. They all describe one thing, so put them together.

In `variables.tf`, replace the variable `instance_type` with this one:

```hcl
variable "server" {
  description = "Settings for the web server"
  type = object({
    instance_type = string
    disk_gb       = number
    encrypted     = bool
  })
  default = {
    instance_type = "t3.micro"
    disk_gb       = 10
    encrypted     = true
  }
}
```

Use it in the server, and add the disk:

```hcl
  instance_type          = var.server.instance_type
```

```hcl
  root_block_device {
    volume_size = var.server.disk_gb
    encrypted   = var.server.encrypted
  }
```

If you made a `terraform.tfvars` file, change it too:

```hcl
server = {
  instance_type = "t3.micro"
  disk_gb       = 10
  encrypted     = true
}
```

| Type | Means | Example |
|---|---|---|
| `string`, `number`, `bool` | One value | `10` |
| `list(string)` | Many values of one type, in order | `["a", "b"]` |
| `map(string)` | Named values of one type | `{ Owner = "Ravi" }` |
| `object({ ... })` | Named settings, each with its own type | The server above |

**See the type at work.** Send a word where a number belongs:

```bash
terraform plan -var='server={instance_type="t3.micro",disk_gb="big",encrypted=true}'
```

Terraform refuses it and says `a number is required`. Without a type, the mistake would travel all the way to AWS.

**Read more:** [Type constraints](https://developer.hashicorp.com/terraform/language/expressions/type-constraints)

## 3.8 Refuse bad input

**New term: validation rule.** A check on a value, before AWS sees it.

`m5.24xlarge` is a perfectly good string, so the type accepts it. Your budget doesn't. A type checks the shape. A validation rule checks the value.

Add this inside the `server` variable, below `default`:

```hcl
  validation {
    condition     = contains(["t3.micro", "t3.small"], var.server.instance_type)
    error_message = "Use t3.micro or t3.small in this course."
  }
```

And this inside `environment`:

```hcl
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
```

`contains` is true when the list holds the value. If the condition is false, Terraform stops and shows your message.

```bash
terraform plan -var="environment=production"
```

```text
Error: Invalid value for variable

environment must be dev or prod.
```

Write the message for the person who sees it. Say what is allowed, not only that something is wrong.

**Read more:** [Validate your configuration](https://developer.hashicorp.com/terraform/language/validate) · [contains](https://developer.hashicorp.com/terraform/language/functions/contains)

## 3.9 Recap and practice

**What you learned**

| Block | What it does | You refer to it as |
|---|---|---|
| `resource` | Creates something | `aws_instance.web` |
| `data` | Reads something | `data.aws_ami.al2023` |
| `variable` | Takes a value in | `var.server` |
| `locals` | Names a value | `local.name` |
| `output` | Gives a value back | `terraform output url` |

**Your turn.** Work in `practice/03-ec2-instance`:

1. Create `prod.tfvars` with `environment = "prod"`, a `t3.small` server and a 20 GB disk. Then create `test.tfvars` for dev, with a `t3.micro` server and an 8 GB disk.
2. Plan with each file, and compare: `terraform plan -var-file=prod.tfvars`
3. Add a second validation rule to `server` that refuses a disk of more than 30 GB.
4. Prove that the rule works, by sending it a disk of 100 GB.
5. Run `terraform destroy`.

<details>
<summary>One way to write the rule</summary>

```hcl
  validation {
    condition     = var.server.disk_gb <= 30
    error_message = "The disk can be 30 GB at most."
  }
```

</details>

**Finished code:** [labs/03-ec2-instance](../labs/03-ec2-instance)

**Next:** how does Terraform remember which server is yours? That is module 4.

---

[← Module 2](02-first-resource.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 4 →](04-state.md)
