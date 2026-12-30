[← Module 10](10-several-providers.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-advanced-patterns.md)

# Module 11: Data, secrets and code

You extend modules without breaking them, keep secrets out of the state, and ship code with Terraform.

**Code:** [modules/vpc](../capstone/modules/vpc), [modules/database](../capstone/modules/database), [modules/orders](../capstone/modules/orders), [infra](../capstone/infra), [platform](../capstone/platform) and [app](../capstone/app) · **Cost:** about $0.33 an hour. The database, queue and function are already part of `capstone/infra`.

**Before you start:** `capstone/infra` and `capstone/platform` must be running, as in [lecture 9.4](09-larger-modules.md#94-use-outputs-outside-terraform) and [lecture 10.4](10-several-providers.md#104-install-software-with-terraform). You also need [Docker](https://docs.docker.com/get-started/get-docker/) for lecture 11.4.

**Lectures**

- [11.1 Extend a module safely](#111-extend-a-module-safely)
- [11.2 Protect what you can't lose](#112-protect-what-you-cant-lose)
- [11.3 Passwords that never reach state](#113-passwords-that-never-reach-state)
- [11.4 Feature switches](#114-feature-switches)
- [11.5 Generate JSON](#115-generate-json)
- [11.6 Write a module from scratch](#116-write-a-module-from-scratch)
- [11.7 Package and deploy code](#117-package-and-deploy-code)
- [11.8 Force a replacement](#118-force-a-replacement)
- [11.9 Run a task after apply](#119-run-a-task-after-apply)
- [11.10 Recap and practice](#1110-recap-and-practice)

## 11.1 Extend a module safely

**New term: backward compatible change.** A change that breaks nobody who already uses the module.

The database needs a home that is even more private than the private subnets: a subnet with no way to the internet at all. We call it an **isolated subnet**. Our VPC module doesn't have it. So we add it. But other people use this module already, and they don't want new subnets tomorrow morning.

It is like a new button on a coffee machine. Nobody minds, as long as the old buttons do the same as yesterday.

**The new input is off by default.** From [modules/vpc/variables.tf](../capstone/modules/vpc/variables.tf):

```hcl
variable "isolated_subnets" {
  description = "Also create subnets with no route to the internet, for databases"
  type        = bool
  default     = false
}
```

If you don't set it, nothing changes. `infra` asks for them:

```hcl
  isolated_subnets   = true
```

What makes them isolated is a route that isn't there:

```hcl
# This table has no aws_route on purpose.
resource "aws_route_table" "isolated" {
  count = var.isolated_subnets ? 1 : 0

  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name}-isolated" }
}
```

**Prove both sides with tests.** One of them checks the people who never asked for it:

```bash
cd capstone/modules/vpc      # from the top of the repository
terraform init
terraform test
```

Look for the line `no_isolated_subnets_unless_you_ask`.

| Safe | Breaks somebody |
|---|---|
| A new input with a default that keeps the old behavior | A new input without a default |
| A new output | Renaming or removing an input or output |
| A new resource that is off by default | A changed default |
| Renaming a resource, with a `moved` block | Renaming a resource without one |

If you have to break something, give the module a new major version, such as 2.0.0, and say what to change.

**Read more:** [Developing modules](https://developer.hashicorp.com/terraform/language/modules/develop) · [Module versions](https://developer.hashicorp.com/terraform/plugin/best-practices/versioning)

## 11.2 Protect what you can't lose

**New terms**

- **prevent_destroy:** Terraform refuses every plan that would delete this resource.
- **Deletion protection:** AWS refuses to delete it, whoever asks.

You can rebuild servers and networks in minutes. A database with a year of orders, you can't. One wrong word in a plan, or one tired click in the console, and it is gone.

A safe has two locks, and each stops somebody else:

| Lock | Where | Stops |
|---|---|---|
| `prevent_destroy` | In Terraform | Terraform only |
| `deletion_protection` | In AWS | Everybody, also a person in the console |

From [modules/database/main.tf](../capstone/modules/database/main.tf):

```hcl
  backup_retention_period   = var.backup_days
  deletion_protection       = var.protect
  skip_final_snapshot       = !var.protect
  final_snapshot_identifier = "${var.name}-final"
```

```hcl
  lifecycle {
    # Set this to true for a database you can't lose. Terraform then refuses
    # any plan that would delete it, and you can't destroy the environment.
    prevent_destroy = false
  }
```

In production, `protect` is on. A deleted database would also leave a last copy behind, the final snapshot. In development both locks are off, because you destroy it every day.

`prevent_destroy` can't use a variable. Terraform needs it before it knows any variables. That is why we use AWS's lock for the difference between dev and prod.

**Try it.** Change `prevent_destroy` to `true` in the module, and ask for a destroy plan:

```bash
cd capstone/infra       # from the top of the repository
terraform plan -destroy -var-file=envs/dev.tfvars
```

```text
Error: Instance cannot be destroyed
```

Set it back to `false`.

**One gap:** if you delete the whole resource block, `prevent_destroy` is gone too, and no longer protects anything. AWS's lock still does. For important data, use both.

**Read more:** [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [aws_db_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance) · [Restore a database](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PIT.html)

## 11.3 Passwords that never reach state

**New term: write-only argument.** Terraform sends the value to AWS, and stores nothing.

A database needs a password. In lecture 4.8 you saw where a normal one ends up: in the state file, as plain text. You also met ephemeral values, which exist only during a run. Now you join the two.

Think of a letter box. You can put something in, but you can't look inside. Arguments that end in `_wo` work like that.

```mermaid
flowchart LR
  r["Random password<br/>ephemeral"] -->|write-only| s[Secrets Manager]
  s -->|ephemeral| t[Terraform run] -->|write-only| d[Database]
```

**1. Make a password that lives only during the run**

```hcl
ephemeral "random_password" "db" {
  length           = 32
  override_special = "!#%^*-_=+" # RDS does not accept / @ " or spaces
}
```

**2. Store it in Secrets Manager,** the AWS service for secrets:

```hcl
resource "aws_secretsmanager_secret_version" "db" {
  secret_id                = aws_secretsmanager_secret.db.id
  secret_string_wo         = ephemeral.random_password.db.result
  secret_string_wo_version = var.password_version
}
```

**3. Read it back and give it to the database**

```hcl
# Read back what was stored, so the database always gets the same password.
ephemeral "aws_secretsmanager_secret_version" "db" {
  secret_id  = aws_secretsmanager_secret_version.db.secret_id
  version_id = aws_secretsmanager_secret_version.db.version_id
}
```

```hcl
  # Write-only: Terraform sends the password to AWS and stores nothing.
  username            = "store_admin"
  password_wo         = ephemeral.aws_secretsmanager_secret_version.db.secret_string
  password_wo_version = var.password_version
```

**Why the version number?** Terraform doesn't store the password, so it can't see whether it changed. It compares the number instead. A higher number means: send it again.

**Look for the password in the state**

```bash
cd capstone/infra       # from the top of the repository
terraform state show module.database.aws_db_instance.this | grep password
```

You find the version number, but not the password.

**Change the password.** In `capstone/infra/main.tf`, add a line to `module "database"`, and plan:

```hcl
  password_version = 2
```

The secret gets a new version, and the database is updated in place.

**Who reads the password then?** The app does, from Secrets Manager, when it connects. Terraform tells it only where the secret is:

```bash
terraform output database
```

**Good to know:** RDS can also create and rotate the password for you, with `manage_master_user_password = true`. That is a good choice at work. This lecture shows the way that works for any service with a write-only argument.

**Read more:** [Write-only arguments](https://developer.hashicorp.com/terraform/language/manage-sensitive-data/write-only) · [Ephemeral values](https://developer.hashicorp.com/terraform/language/manage-sensitive-data/ephemeral) · [aws_secretsmanager_secret_version](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret_version)

## 11.4 Feature switches

**New terms**

- **Optional resource:** a resource with a `count` of 0 or 1.
- **Splat expression:** `[*]`, which takes one attribute from every item.
- **one():** a function that takes a list with one item or none, and gives the item or `null`.

The order service can't run yet, because its image isn't in AWS. But the registry for the image comes from `infra`. So `platform` has to work twice: first without the service, then with it. You need a light switch.

**The switch.** From [api.tf](../capstone/platform/api.tf):

```hcl
locals {
  api_enabled = var.api_image_tag != null
  api_labels  = { app = "store-api" }
}
```

The input is the version of the image. No version, no service. Every resource in that file then has this line:

```hcl
  count = local.api_enabled ? 1 : 0
```

**The other side of the switch.** Something with `count` is a list. If it is off, `[0]` doesn't exist, and `aws_x.this[0].arn` is an error. `[*]` never fails, and `one()` gives you the item or `null`. From [infra/main.tf](../capstone/infra/main.tf):

```hcl
  certificate_arn    = one(data.aws_acm_certificate.this[*].arn)
```

**Try it**

```bash
terraform console
```

```text
> one(["on"])
"on"
> one([])
null
```

**Now switch it on.** First build the image and send it to your registry. Start Docker. On Windows, use Git Bash.

```bash
cd capstone/infra       # from the top of the repository
REPO=$(terraform output -raw api_repository_url)
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/amd64 -t "$REPO:v1" ../app
docker push "$REPO:v1"
```

`--platform linux/amd64` matters on newer Macs. Without it, the container fails with `exec format error`.

Add this line to `capstone/platform/envs/dev.tfvars`:

```hcl
api_image_tag = "v1"
```

```bash
cd ../platform
terraform apply -var-file=envs/dev.tfvars      # 7 to add
terraform output store_url
```

Open the store and press **Buy**. You get an order number, and `Orders stored in the database` goes up by one.

**If the products don't appear,** look at the log of the service:

```bash
kubectl logs -n store -l app=store-api
```

**Don't overdo it.** A module with twenty switches is twenty modules in one. If the on and off versions have little in common, make two modules.

**Read more:** [count](https://developer.hashicorp.com/terraform/language/meta-arguments/count) · [Splat expressions](https://developer.hashicorp.com/terraform/language/expressions/splat) · [one](https://developer.hashicorp.com/terraform/language/functions/one)

## 11.5 Generate JSON

**New term: jsonencode.** A function that turns Terraform values into JSON.

Many AWS settings want a JSON document as text. You could write it as text in your code. Then a missing bracket shows up only when AWS complains, and you can't use a variable easily.

You know `yamlencode` from lecture 10.4. This is its brother. The example is a clean-up rule: every image you push stays in the registry, and you pay for all of them. From [registry.tf](../capstone/infra/registry.tf):

```hcl
# Old images cost money, so keep the newest 20.
resource "aws_ecr_lifecycle_policy" "api" {
  repository = aws_ecr_repository.api.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the newest 20 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 20
      }
      action = { type = "expire" }
    }]
  })
}
```

You write normal Terraform values, and the function writes the brackets, commas and quotes. The names inside, such as `rulePriority`, belong to AWS, so they must be exactly as AWS wants them.

**Try it**

```bash
terraform console
```

```text
> jsonencode({ keep = 20, rules = ["a", "b"] })
"{\"keep\":20,\"rules\":[\"a\",\"b\"]}"
```

The backslashes appear only because the console shows a text in quotes.

**Three ways to write JSON**

| For | Use |
|---|---|
| IAM policies | `aws_iam_policy_document`, because it knows the rules of IAM |
| Any other JSON | `jsonencode` |
| JSON that somebody gave you as a file | `file("policy.json")` |

`jsondecode` goes the other way, and reads JSON into Terraform values. You used it in lecture 9.1.

**Read more:** [jsonencode](https://developer.hashicorp.com/terraform/language/functions/jsonencode) · [aws_ecr_lifecycle_policy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_lifecycle_policy)

## 11.6 Write a module from scratch

**New term: module structure.** The files that people expect to find in every module.

In module 7 you moved existing code into a module. This time you start with an empty folder. The example is a **queue**: a waiting line for messages between two programs. If a message fails again and again, it goes into a second queue, where a person can look at it.

| File | Holds |
|---|---|
| `main.tf` | The resources |
| `variables.tf` | The inputs, each with a type and a description |
| `outputs.tf` | What callers need |
| `versions.tf` | The versions it works with. No provider block. |
| `README.md` | What it does, and an example |
| `tests/` | The tests |

If every module looks like this, everybody finds their way around.

**Step 1. Start with the interface.** What does the caller need to say, and what do they want back? Create `practice/11-queue/modules/queue/variables.tf`:

```hcl
variable "name" {
  description = "Name of the queue"
  type        = string
}

variable "max_attempts" {
  description = "How many times to try a message before it moves to the failed queue"
  type        = number
  default     = 3

  validation {
    condition     = var.max_attempts >= 1 && var.max_attempts <= 10
    error_message = "Use 1 to 10 attempts."
  }
}
```

And `outputs.tf`:

```hcl
output "queue" {
  description = "Send new messages here"
  value = {
    url = aws_sqs_queue.this.url
    arn = aws_sqs_queue.this.arn
  }
}

output "failed_queue" {
  description = "Messages that failed too many times"
  value = {
    url = aws_sqs_queue.failed.url
    arn = aws_sqs_queue.failed.arn
  }
}
```

**Step 2. Then the resources.** `main.tf`:

```hcl
resource "aws_sqs_queue" "failed" {
  name                      = "${var.name}-failed"
  message_retention_seconds = 14 * 24 * 60 * 60 # 14 days, the longest that SQS allows
}

resource "aws_sqs_queue" "this" {
  name = var.name

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.failed.arn
    maxReceiveCount     = var.max_attempts
  })
}
```

**Step 3. Versions.** Copy `versions.tf` from [modules/s3-bucket](../capstone/modules/s3-bucket/versions.tf).

**Step 4. A test.** `tests/queue.tftest.hcl`:

```hcl
mock_provider "aws" {}

run "failed_queue_gets_its_own_name" {
  command = plan

  variables {
    name = "orders"
  }

  assert {
    condition     = aws_sqs_queue.failed.name == "orders-failed"
    error_message = "The failed queue must be easy to recognize."
  }
}

run "rejects_zero_attempts" {
  command = plan

  variables {
    name         = "orders"
    max_attempts = 0
  }

  expect_failures = [var.max_attempts]
}
```

```bash
cd practice/11-queue/modules/queue      # from the top of the repository
terraform init
terraform test          # 2 passed, 0 failed
```

**Step 5. The README.** Two sentences and an example are enough. Compare with [this one](../capstone/modules/orders/README.md).

**The finished version** in our project is [modules/orders](../capstone/modules/orders). It has the same two queues, plus the function from the next lecture.

**Read more:** [Standard module structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure) · [aws_sqs_queue](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sqs_queue)

## 11.7 Package and deploy code

**New terms**

- **archive_file:** a data source that makes a zip file.
- **source_code_hash:** the fingerprint of the code that runs in AWS.

Something has to read the queue. We use AWS Lambda, which runs a small program when there is work, and needs no server. Ours is [receipt.py](../capstone/modules/orders/src/receipt.py). It writes a receipt to S3 and sends an email.

Lambda wants a zip file. You could make it by hand, and one day you forget it. From [modules/orders/main.tf](../capstone/modules/orders/main.tf):

```hcl
data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/receipt.py"
  output_path = "${path.module}/build/receipt.zip"
}
```

```hcl
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256
```

It is the idea from lecture 10.6 again. The file name never changes, but the fingerprint does. So Terraform updates the function when the code changes, **and only then**.

**Get the emails.** Add your own address to `capstone/infra/envs/dev.tfvars`:

```hcl
shop_email = "you@example.com"
```

**Try it.** First, a plan without a code change:

```bash
cd capstone/infra       # from the top of the repository
terraform apply -var-file=envs/dev.tfvars      # 1 to add: the email subscription
```

Click the link in the email from AWS to confirm. Then change a comment in `receipt.py`, and plan:

```bash
terraform plan -var-file=envs/dev.tfvars
```

`source_code_hash` changes, and the function is updated in place. Apply it, and press **Buy** in the store. The email arrives after a few seconds.

**Look at the receipts and the log**

```bash
terraform output orders
aws s3 ls "s3://RECEIPTS_BUCKET/receipts/"
aws logs tail /aws/lambda/tfcourse-dev-receipts --since 10m --region us-east-1
```

On Windows, put `MSYS_NO_PATHCONV=1` in front of the last command.

**When not to do this:** if your code needs a build step or has many libraries, let your pipeline make the package. Terraform then only points to it.

**Read more:** [archive_file](https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file) · [aws_lambda_function](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function)

## 11.8 Force a replacement

**New terms**

- **terraform_data:** a resource that holds a value and creates nothing in AWS.
- **replace_triggered_by:** rebuild me when that one changes.

A resource called an **event source mapping** connects the queue to the function. Sometimes such a connection hangs, and you want to build it new. In lecture 4.4 you used `-replace` for that. But this is a command that somebody has to remember. How do you put it in the code, so that a colleague can review it?

`replace_triggered_by` watches another resource. It can't watch a variable, so we need a small helper that holds the value. From [modules/orders/main.tf](../capstone/modules/orders/main.tf):

```hcl
# Holds a value and creates nothing. A new value rebuilds the trigger below.
resource "terraform_data" "trigger" {
  input = var.trigger_version
}
```

```hcl
  lifecycle {
    replace_triggered_by = [terraform_data.trigger]
  }
```

The number is like the reset button on a router. It has no meaning. You press it by raising it.

**Try it.** In `capstone/infra/main.tf`, add this line to `module "orders"`, and plan:

```hcl
  trigger_version = 2
```

```bash
cd capstone/infra       # from the top of the repository
terraform plan -var-file=envs/dev.tfvars
```

```text
Plan: 1 to add, 1 to change, 1 to destroy.
```

One change is the helper with its new number. The connection is destroyed and created again. Nothing is lost, because the messages wait in the queue.

| You want to rebuild | Use |
|---|---|
| Once, right now | `terraform apply -replace=ADDRESS` |
| Whenever another resource changes, or as a reviewed change | `replace_triggered_by` |

**In older code** you will see `null_resource`. `terraform_data` replaces it, and is built into Terraform.

**Read more:** [replace_triggered_by](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) · [terraform_data](https://developer.hashicorp.com/terraform/language/resources/terraform-data)

## 11.9 Run a task after apply

**New terms**

- **Action:** an operation that Terraform runs, and that isn't a resource.
- **Action trigger:** says when it runs.

You update the function, and the apply is green. But does the new code start at all? You find out when the next customer orders. It would be better to try it right away.

A test run isn't a resource. There is nothing to create, and nothing to delete later. For such things Terraform has actions:

```hcl
# An action runs an operation. It is not a resource, so it has no state.
# An empty batch proves that the code loads, and writes no receipt.
action "aws_lambda_invoke" "smoke_test" {
  config {
    function_name = local.function_name
    payload       = jsonencode({ Records = [] })
  }
}
```

**When does it run?** The function says so:

```hcl
  lifecycle {
    # Try the new code straight away, instead of waiting for the next order.
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.aws_lambda_invoke.smoke_test]
    }
  }
```

**Try it.** Change a comment in `receipt.py` again. The plan now tells you about the action too:

```bash
cd capstone/infra       # from the top of the repository
terraform plan -var-file=envs/dev.tfvars
```

```text
Plan: 0 to add, 1 to change, 0 to destroy. Actions: 1 to invoke.
```

**Or run it by hand,** at any time, with no other change:

```bash
terraform apply -var-file=envs/dev.tfvars \
  -invoke=module.orders.action.aws_lambda_invoke.smoke_test
```

**Break it on purpose.** Write `import nothing_here` at the top of `receipt.py`, and apply. The update itself works, but the action fails, and you know it now and not tomorrow. Undo it with `git checkout -- ../modules/orders/src/receipt.py`, and apply again.

**In older code** you will see provisioners, such as `local-exec`, for this. They run commands on your own computer, and you don't see them in the plan. Look for an action first.

**Read more:** [Actions](https://developer.hashicorp.com/terraform/language/invoke-actions) · [aws_lambda_invoke action](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/actions/lambda_invoke)

## 11.10 Recap and practice

**What you learned**

| You want to | Use |
|---|---|
| Improve a module that others use | New inputs that are off by default, and a test |
| Protect data | `prevent_destroy` and deletion protection |
| Send a secret and store nothing | Ephemeral values and write-only arguments |
| Switch something on or off | `count`, and `one()` to read it |
| Write JSON | `jsonencode` |
| Update only when the code changes | A hash |
| Rebuild on purpose | `replace_triggered_by` |
| Run something once after an apply | An action |

**Your turn.** Write a module for an SNS topic from scratch. SNS sends one message to everybody who has subscribed. You need no AWS account until the last step:

1. Create `practice/11-queue/modules/topic`, with the files from lecture 11.6.
2. Inputs: `name`, `email` (optional) and `enabled`, a switch that is on by default.
3. When `enabled` is false, the module creates nothing. When `email` is `null`, there is a topic but no subscription.
4. Output `arn`. It must be `null` when the module is off, not an error.
5. Write a test for the module when it is on, and one for when it is off.

<details>
<summary>Show the code</summary>

`main.tf`:

```hcl
resource "aws_sns_topic" "this" {
  count = var.enabled ? 1 : 0

  name = var.name
}

resource "aws_sns_topic_subscription" "email" {
  count = var.enabled && var.email != null ? 1 : 0

  topic_arn = aws_sns_topic.this[0].arn
  protocol  = "email"
  endpoint  = var.email
}
```

`variables.tf`:

```hcl
variable "name" {
  description = "Name of the topic"
  type        = string
}

variable "email" {
  description = "Who gets the messages. Leave null for nobody."
  type        = string
  default     = null
}

variable "enabled" {
  description = "Set to false to create nothing"
  type        = bool
  default     = true
}
```

`outputs.tf`:

```hcl
output "arn" {
  description = "ARN of the topic, or null when the module is off"
  value       = one(aws_sns_topic.this[*].arn)
}
```

`tests/topic.tftest.hcl`:

```hcl
mock_provider "aws" {}

variables {
  name = "alerts"
}

run "creates_a_topic" {
  command = plan

  assert {
    condition     = length(aws_sns_topic.this) == 1
    error_message = "The module is on by default."
  }
}

run "off_creates_nothing" {
  command = plan

  variables {
    enabled = false
  }

  assert {
    condition     = length(aws_sns_topic.this) == 0 && output.arn == null
    error_message = "A module that is off must create nothing."
  }
}
```

</details>

**If you are stopping here,** destroy `platform`, then `infra`. Also delete the `api_image_tag` line from `platform/envs/dev.tfvars`, because the registry and its image go too.

```bash
cd capstone/platform    # from the top of the repository
terraform destroy -var-file=envs/dev.tfvars
cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

**Next:** module 12 has the patterns that you meet in large projects: two Regions, values that nobody knows yet, and one map that drives everything.

---

[← Module 10](10-several-providers.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-advanced-patterns.md)
