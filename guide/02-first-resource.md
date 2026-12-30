[← Module 1](01-meet-terraform.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 3 →](03-terraform-language.md)

# Module 2: Your first resource

You create, change and destroy a real S3 bucket.

**Finished code:** [labs/02-first-bucket](../labs/02-first-bucket) · **Cost:** an empty bucket costs nothing

**Lectures**

- [2.1 Install the tools](#21-install-the-tools)
- [2.2 Prepare your AWS account](#22-prepare-your-aws-account)
- [2.3 Write your first configuration](#23-write-your-first-configuration)
- [2.4 Init, plan and apply](#24-init-plan-and-apply)
- [2.5 Change it, then destroy it](#25-change-it-then-destroy-it)

## 2.1 Install the tools

**New idea: command-line interface (CLI).** Controlling a tool by typing commands.

**Terraform**

macOS, with [Homebrew](https://brew.sh):

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

Windows, in PowerShell:

```powershell
winget install HashiCorp.Terraform
```

Linux: copy the commands for your distribution from the [Terraform install page](https://developer.hashicorp.com/terraform/install).

**AWS CLI version 2**

Use the installer for your system from the [AWS CLI install page](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html). You need version 2.32.0 or later, because older ones don't have `aws login`.

**Editor**

[Visual Studio Code](https://code.visualstudio.com) with the extension **HashiCorp Terraform**. Turn on **Format On Save** in its settings.

**Check everything**

Open a new terminal, then run:

```bash
terraform version   # 1.17 or later in the 1 series
aws --version       # 2.32.0 or later
git --version
```

**Get the course code**

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
mkdir practice
```

Type your own code in the `practice` folder. Git ignores it, so your files stay on your computer. The finished version of each lab is in `labs`, for when you want to compare.

> **On Windows,** the `bash` commands in this guide work in Git Bash, which comes with [Git for Windows](https://git-scm.com/downloads/win).

**If it doesn't work:** "command not found" usually means that the terminal was open during the install. Close it and open a new one.

**Read more:** [Install Terraform](https://developer.hashicorp.com/terraform/install)

## 2.2 Prepare your AWS account

**New idea: temporary credentials.** Sign-ins that expire, so there is no permanent key to leak.

Use an AWS account that is only for learning.

1. Sign in as the root user and turn on multi-factor authentication (MFA).
2. Open **IAM**, then **Users**, then **Create user**. Name it `admin` and give it access to the console.
3. Attach the policy **AdministratorAccess**. It is a very broad permission, and it is reasonable only because this is a learning account.
4. Turn on MFA for the `admin` user too, then sign in as `admin`.
5. Open **Budgets** and create a monthly cost budget with your email address. Choose an amount you would be comfortable losing, such as 20 dollars.

> A budget sends a warning. It does **not** stop your resources. Destroy each lab when you finish it.

Now connect your terminal:

```bash
aws login
```

Enter `us-east-1` when it asks for a Region, then sign in as `admin` in the browser window. Check who you are:

```bash
aws sts get-caller-identity
```

You should see your account number, and an `Arn` that ends in `user/admin`. If it ends in `root`, run `aws logout` and sign in again as `admin`.

Terraform finds these credentials by itself. **Never write a password or key in your code.** A session lasts 12 hours at most, so run `aws login` again when it ends.

**If Terraform can't find your credentials** but the `aws` command works, pass them on for the current terminal:

```bash
eval "$(aws configure export-credentials --format env)"
```

Those copies expire after a short time. Close that terminal when you are done.

**Read more:** [aws login](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sign-in.html) · [AWS provider authentication](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 2.3 Write your first configuration

**New idea: resource.** One thing that you want to exist.

```bash
mkdir -p practice/02-first-bucket
cd practice/02-first-bucket
```

Create a file called `main.tf` with these three blocks.

**1. Which versions we need**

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
```

**2. Where to work**

```hcl
provider "aws" {
  region = "us-east-1"
}
```

**3. What we want**

```hcl
# Terraform adds a unique suffix, because bucket names are global.
resource "aws_s3_bucket" "first" {
  bucket_prefix = "my-first-terraform-"

  tags = {
    Name = "My first Terraform bucket"
  }
}
```

How to read the resource block:

| Part | Meaning |
|---|---|
| `resource` | I want this to exist |
| `"aws_s3_bucket"` | The type. The part before the first `_` is the provider. |
| `"first"` | A name you choose. It is used only inside your code, and AWS never sees it. |
| `bucket_prefix` | Bucket names must be unique across all AWS customers, so Terraform adds a unique ending |
| `tags` | Labels that help you find things and see what they cost |

You are not expected to remember the settings. Look them up in the Registry, as everybody does.

**Read more:** [resource block](https://developer.hashicorp.com/terraform/language/block/resource) · [aws_s3_bucket](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)

## 2.4 Init, plan and apply

**New idea: execution plan.** A preview of every change.

Run these in the folder that holds your `main.tf`.

```bash
terraform init
```

Init downloads the AWS provider and creates two things:

| Created | What it is | Put it in Git? |
|---|---|---|
| `.terraform/` | The downloaded provider | No |
| `.terraform.lock.hcl` | The exact provider version that was chosen | Yes, so your team gets the same one |

```bash
terraform plan
```

You should see a green `+` next to the bucket, and this last line:

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

`(known after apply)` means that AWS decides the value, so Terraform can't know it yet.

```bash
terraform apply
```

Read the plan, type the full word `yes`, and press Enter. Then look for the bucket in the S3 console, or list your buckets:

```bash
aws s3 ls
```

Run `terraform apply` once more. It answers `No changes`, because the one bucket you asked for already exists.

There is now a file called `terraform.tfstate`. It is Terraform's memory. Don't edit it, delete it or put it in Git.

**Read more:** [init](https://developer.hashicorp.com/terraform/cli/commands/init) · [plan](https://developer.hashicorp.com/terraform/cli/commands/plan) · [apply](https://developer.hashicorp.com/terraform/cli/commands/apply) · [Lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock)

## 2.5 Change it, then destroy it

**New idea: replacement.** A change that deletes the resource and builds a new one.

**A safe change.** Add a tag:

```hcl
  tags = {
    Name  = "My first Terraform bucket"
    Owner = "Platform team"
  }
```

```bash
terraform plan    # shows ~ and "1 to change"
terraform apply
```

**A dangerous change.** Edit the prefix, and run a plan only:

```hcl
  bucket_prefix = "my-second-terraform-"
```

```bash
terraform plan    # shows -/+ and "must be replaced"
```

AWS can't rename a bucket, so Terraform would delete it and create another. The plan marks the line that causes it with `# forces replacement`. For an empty bucket that is fine. For a database full of customers it would be a disaster. Undo this edit.

| Sign | Meaning |
|---|---|
| `+` | Create |
| `~` | Update in place |
| `-` | Destroy |
| `-/+` | Replace: destroy, then create |

**Clean up**

```bash
terraform destroy
```

Type `yes`. The bucket is gone, but you still have the code, so `terraform apply` can bring it back at any time.

**Read more:** [destroy](https://developer.hashicorp.com/terraform/cli/commands/destroy) · [How Terraform changes resources](https://developer.hashicorp.com/terraform/language/resources)

---

[← Module 1](01-meet-terraform.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 3 →](03-terraform-language.md)
