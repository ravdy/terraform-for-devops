[← Module 10](10-app-on-kubernetes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-domain-security-monitoring.md)

# Module 11: Database, secrets and images

You add a PostgreSQL database that only the app can reach, an order service that you package yourself, and a queue that turns each order into a receipt.

**Code:** [modules/database](../capstone/modules/database), [modules/orders](../capstone/modules/orders), [infra](../capstone/infra), [platform](../capstone/platform) and [app](../capstone/app) · **Cost:** the dev database costs about $0.40 a day, and is already part of `capstone/infra`. The queue, function and receipts cost almost nothing at this size.

**Before you start:** `capstone/infra` and `capstone/platform` must be running. You also need [Docker](https://docs.docker.com/get-started/get-docker/) for lecture 11.4.

**Lectures**

- [11.1 A private home for the database](#111-a-private-home-for-the-database)
- [11.2 Create a PostgreSQL database](#112-create-a-postgresql-database)
- [11.3 Keep the password out of Terraform](#113-keep-the-password-out-of-terraform)
- [11.4 Store your own container image](#114-store-your-own-container-image)
- [11.5 Connect the app to the database](#115-connect-the-app-to-the-database)
- [11.6 Back up and restore](#116-back-up-and-restore)
- [11.7 Take orders with a queue](#117-take-orders-with-a-queue)
- [11.8 Run code without servers](#118-run-code-without-servers)
- [11.9 Connect the queue to the function](#119-connect-the-queue-to-the-function)
- [11.10 Handle failed orders](#1110-handle-failed-orders)

## 11.1 A private home for the database

**New idea: isolated subnet.** A subnet with no route to the internet at all.

| Subnet | Out to the internet | In from the internet | Holds |
|---|---|---|---|
| Public | Yes | Yes | Load balancers |
| Private | Yes, through NAT | No | Servers and nodes |
| **Isolated** | **No** | **No** | The database |

What makes it isolated is a route that isn't there. From [modules/vpc/main.tf](../capstone/modules/vpc/main.tf):

```hcl
# This table has no aws_route on purpose.
resource "aws_route_table" "isolated" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.name}-isolated" }
}
```

A DB subnet group tells RDS which subnets it may use:

```hcl
resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids
}
```

Only the security group of the Kubernetes nodes may connect, on the PostgreSQL port 5432:

```hcl
resource "aws_vpc_security_group_ingress_rule" "postgres" {
  for_each = var.allowed_security_group_ids

  security_group_id            = aws_security_group.this.id
  description                  = "PostgreSQL from ${each.key}"
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
```

**Read more:** [aws_db_subnet_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_subnet_group)

## 11.2 Create a PostgreSQL database

**New idea: Multi-AZ.** A standby copy in a second zone.

Amazon RDS runs, patches and backs up the database for you. From [modules/database/main.tf](../capstone/modules/database/main.tf):

```hcl
resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = "postgres"
  engine_version = "17"
  instance_class = var.instance_class
  db_name        = "store"
  multi_az       = var.multi_az
```

| Setting | Why |
|---|---|
| `engine_version = "17"` | Only the main version, so AWS can install small updates |
| `multi_az` | On in production, off in development. If one zone fails, AWS switches to the standby. It doubles the price, and you can't read from the standby. |
| `storage_encrypted = true` | Set it on the first day. You can't switch it on later for an existing database. |
| `max_allocated_storage = 100` | Lets the disk grow by itself from 20 GB up to 100 GB |
| `publicly_accessible = false` | No public address |

A database takes ten minutes or more to create. Look at yours:

```bash
aws rds describe-db-instances --db-instance-identifier tfcourse-dev --region us-east-1 \
  --query "DBInstances[0].[DBInstanceStatus,EngineVersion,MultiAZ,PubliclyAccessible]" --output table
```

**Read more:** [aws_db_instance](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/db_instance) · [Multi-AZ](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZ.html)

## 11.3 Keep the password out of Terraform

**New idea: managed secret.** AWS creates, stores and rotates the password.

| Where the password is | Problem |
|---|---|
| In the code | It is in Git forever |
| In a `sensitive` variable | It can still be in the state file as plain text |
| **Managed by RDS** | None of these. Terraform never knows it. |

```hcl
  # AWS creates the password and keeps it in Secrets Manager.
  username                    = "store_admin"
  manage_master_user_password = true
```

By default, AWS changes the password every seven days. Terraform knows only where the secret is:

```hcl
    secret_arn = aws_db_instance.this.master_user_secret[0].secret_arn
```

**Read the secret yourself,** but not while you share your screen:

```bash
cd capstone/infra       # from the top of the repository
terraform output database
aws secretsmanager get-secret-value --secret-id SECRET_ARN --region us-east-1 \
  --query SecretString --output text
```

**Remember:** Terraform should know where a secret is, and never what it is.

**Read more:** [Passwords with RDS and Secrets Manager](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-secrets-manager.html) · [Sensitive data in Terraform](https://developer.hashicorp.com/terraform/language/manage-sensitive-data)

## 11.4 Store your own container image

**New idea: container registry.** A private store for your images.

The app in [capstone/app](../capstone/app) is one short Python file, the **order service**. It lists products, and it saves orders in the database. Its image goes to ECR. From [registry.tf](../capstone/infra/registry.tf):

```hcl
resource "aws_ecr_repository" "api" {
  name                 = "${local.name}-api"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = var.environment != "prod"

  image_scanning_configuration {
    scan_on_push = true
  }
}
```

- `IMMUTABLE` means that `v1` always stays the same image. To release a change, use a new tag, such as `v2`.
- `scan_on_push` checks each new image for known security problems.

**Build and push.** Start Docker first. On Windows, use Git Bash.

```bash
cd capstone/infra       # from the top of the repository
REPO=$(terraform output -raw api_repository_url)
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/amd64 -t "$REPO:v1" ../app
docker push "$REPO:v1"
```

`--platform linux/amd64` matters on newer Macs. Without it, the container fails with `exec format error`.

If the push says that the tag is immutable, you have already pushed `v1`.

**Read more:** [aws_ecr_repository](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository) · [Push an image to ECR](https://docs.aws.amazon.com/AmazonECR/latest/userguide/docker-push-ecr-image.html)

## 11.5 Connect the app to the database

**New idea: secret injection.** Giving a pod a password without writing it down.

```mermaid
sequenceDiagram
  participant P as Pod
  participant S as Secrets Manager
  participant D as PostgreSQL
  P->>S: Give me this secret (Pod Identity)
  S-->>P: User name and password
  P->>D: Connect
```

The pod may read one secret and add messages to one queue, and nothing else. You meet the queue in lecture 11.7. From [api.tf](../capstone/platform/api.tf):

```hcl
data "aws_iam_policy_document" "api" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [local.infra.database.secret_arn]
  }

  statement {
    actions   = ["sqs:SendMessage"]
    resources = [local.infra.orders.queue.arn]
  }
}
```

The Deployment tells the app where to look. Its environment variables hold the secret's address, never the secret:

```hcl
              DB_SECRET_ARN = local.infra.database.secret_arn
```

The app asks for the password each time it connects, so a changed password needs no action from you.

**Switch the order service on.** Add this line to `capstone/platform/envs/dev.tfvars`:

```hcl
api_image_tag = "v1"
```

```bash
cd ../platform
terraform apply -var-file=envs/dev.tfvars      # 7 to add
terraform output store_url
```

Open the store and press **Buy**. You get an order number, and the line `Orders stored in the database` goes up by one. Now prove that the orders are in the database, by deleting the pods:

```bash
kubectl delete pods -n store -l app=store-api
kubectl get pods -n store
```

Kubernetes starts new pods. Refresh the page, and your orders are still counted.

**If the products don't appear,** look at the order service's log:

```bash
kubectl logs -n store -l app=store-api
```

**Read more:** [aws_iam_policy_document](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) · [kubernetes_service_v1](https://registry.terraform.io/providers/hashicorp/kubernetes/latest/docs/resources/service_v1)

## 11.6 Back up and restore

**New idea: point-in-time recovery.** Restoring to any chosen minute.

Multi-AZ protects you from a broken zone. Backups protect you from people: if somebody deletes a table, the standby deletes it too.

```hcl
  backup_retention_period   = var.backup_days
  deletion_protection       = var.protect
  skip_final_snapshot       = !var.protect
  final_snapshot_identifier = "${var.name}-final"
```

| | Dev | Prod |
|---|---|---|
| Days of backups | 7 | 30 |
| Deletion protection | Off | On |
| Final snapshot when deleted | No | Yes |

**Practice a restore.** It creates a second database next to the original and never overwrites it:

```bash
aws rds restore-db-instance-to-point-in-time \
  --source-db-instance-identifier tfcourse-dev \
  --target-db-instance-identifier tfcourse-dev-restored \
  --use-latest-restorable-time \
  --db-subnet-group-name tfcourse-dev \
  --no-publicly-accessible \
  --region us-east-1
aws rds wait db-instance-available --db-instance-identifier tfcourse-dev-restored --region us-east-1
```

To go back to a chosen moment, replace `--use-latest-restorable-time` with `--restore-time 2027-01-15T14:04:00Z`. The time is in UTC.

**Delete the copy.** Terraform doesn't manage it, and it costs money:

```bash
aws rds delete-db-instance --db-instance-identifier tfcourse-dev-restored \
  --skip-final-snapshot --region us-east-1
```

**Two kinds of lock**

| Lock | Stops |
|---|---|
| `prevent_destroy`, in Terraform | Terraform only |
| `deletion_protection`, in AWS | Everybody, including a person who clicks delete in the console |

**Read more:** [Point-in-time recovery](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PIT.html) · [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)

## 11.7 Take orders with a queue

**New idea: message queue.** A waiting line between two programs.

If the order service wrote the receipt and sent the email itself, the customer would wait for all of it. If the email failed, the order would fail too. So it does only the part that can't wait, and puts the rest in a queue.

```mermaid
sequenceDiagram
  participant C as Customer
  participant O as Order service
  participant D as PostgreSQL
  participant Q as SQS queue
  C->>O: Buy running shoes
  O->>D: Save the order
  O->>Q: Add a message
  O-->>C: Your order number
```

The queue service on AWS is SQS. The queue is in a new module, [modules/orders](../capstone/modules/orders/main.tf):

```hcl
resource "aws_sqs_queue" "orders" {
  name = "${var.name}-store-orders"

  # While one function works on an order, nobody else can see it.
  # AWS recommends at least six times the function's timeout.
  visibility_timeout_seconds = 6 * local.timeout_seconds

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.failed_orders.arn
    maxReceiveCount     = var.max_attempts
  })
}
```

| Setting | Meaning |
|---|---|
| `visibility_timeout_seconds` | How long a message stays hidden while somebody works on it. Here it is 180 seconds. |
| `redrive_policy` | Where a message goes after too many failed tries. Lecture 11.10 uses it. |

A message holds only what the receipt needs, and no customer details:

```json
{"order_id": 1042, "product": "Running shoes", "quantity": 1, "total_cents": 6000}
```

[infra/main.tf](../capstone/infra/main.tf) calls the module, and gives it a private bucket for the receipts:

```hcl
module "receipts_bucket" {
  source = "../modules/s3-bucket"

  name_prefix   = "${local.name}-receipts-"
  force_destroy = var.environment != "prod"
}

module "orders" {
  source = "../modules/orders"

  name            = local.name
  shop_email      = var.shop_email
  receipts_bucket = module.receipts_bucket
}
```

**See it.** If you deployed the finished `infra`, the queue is already there:

```bash
cd capstone/infra       # from the top of the repository
terraform output orders
```

**Read more:** [aws_sqs_queue](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sqs_queue) · [Visibility timeout](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html)

## 11.8 Run code without servers

**New idea: serverless function.** Code that runs only when something happens.

AWS Lambda runs a function for you. There is no server to look after, and you pay only while it runs. Ours is [receipt.py](../capstone/modules/orders/src/receipt.py). For each order it writes a small receipt to S3, and publishes a message to SNS, which emails the shop team.

**Terraform makes the zip file** that Lambda needs:

```hcl
data "archive_file" "function" {
  type        = "zip"
  source_file = "${path.module}/src/receipt.py"
  output_path = "${path.module}/build/receipt.zip"
}
```

**The function:**

```hcl
resource "aws_lambda_function" "receipts" {
  function_name    = local.function_name
  role             = aws_iam_role.function.arn
  runtime          = "python3.13"
  handler          = "receipt.handler"
  architectures    = ["arm64"]
  timeout          = local.timeout_seconds
  filename         = data.archive_file.function.output_path
  source_code_hash = data.archive_file.function.output_base64sha256
```

| Setting | Meaning |
|---|---|
| `handler` | The file and the function to call: `handler` in `receipt.py` |
| `timeout` | Stop after this many seconds. Here it is 30. |
| `source_code_hash` | A fingerprint of the code. When the code changes, Terraform updates the function. |

**Its role allows four things only:** read this queue, write under `receipts/` in this bucket, publish to this topic, and write its own log. For example:

```hcl
  statement {
    actions   = ["s3:PutObject"]
    resources = ["${var.receipts_bucket.arn}/receipts/*"]
  }
```

**Get the emails.** Add your own address to `capstone/infra/envs/dev.tfvars`:

```hcl
shop_email = "you@example.com"
```

```bash
cd capstone/infra       # from the top of the repository
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars
```

Then click the link in the email from AWS to confirm. Until you do, no order emails arrive.

**Read more:** [aws_lambda_function](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_function) · [archive_file](https://registry.terraform.io/providers/hashicorp/archive/latest/docs/data-sources/file) · [What is Lambda?](https://docs.aws.amazon.com/lambda/latest/dg/welcome.html)

## 11.9 Connect the queue to the function

**New idea: event source mapping.** The link that makes Lambda read a queue.

You never call the function yourself. Lambda watches the queue, and calls the function when an order arrives:

```hcl
resource "aws_lambda_event_source_mapping" "orders" {
  event_source_arn = aws_sqs_queue.orders.arn
  function_name    = aws_lambda_function.receipts.arn
  batch_size       = 10

  # If one order in a batch fails, only that one is tried again.
  function_response_types = ["ReportBatchItemFailures"]

  # The function needs its permissions before it can read the queue.
  depends_on = [aws_iam_role_policy.function]
}
```

Lambda can hand over up to ten orders at once. The function answers with a list of the ones that failed, and only those go back to the queue.

> **SQS can deliver a message more than once.** So the receipt's file name is the order number. If the same order arrives twice, the second receipt replaces the first. The shop team may then get two emails.

**Follow one order.** Press **Buy** in the store, then:

```bash
cd capstone/infra       # from the top of the repository
BUCKET=$(terraform output -json orders | python3 -c 'import json,sys; print(json.load(sys.stdin)["receipts_bucket"])')
aws s3 ls "s3://$BUCKET/receipts/"
aws s3 cp "s3://$BUCKET/receipts/1001.json" -      # use one of the names from the list
aws logs tail /aws/lambda/tfcourse-dev-receipts --since 10m --region us-east-1
```

If you don't have Python, run `terraform output orders` and copy the bucket's name. On Windows, put `MSYS_NO_PATHCONV=1` in front of the last command.

**Read more:** [aws_lambda_event_source_mapping](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lambda_event_source_mapping) · [Lambda with SQS](https://docs.aws.amazon.com/lambda/latest/dg/with-sqs.html)

## 11.10 Handle failed orders

**New idea: dead-letter queue.** A place for messages that keep failing.

Without one, a broken order would come back again and again. After three failed tries, SQS moves it to a second queue, where it waits up to 14 days for a person:

```hcl
resource "aws_sqs_queue" "failed_orders" {
  name                      = "${var.name}-store-orders-failed"
  message_retention_seconds = 14 * 24 * 60 * 60 # 14 days, the longest that SQS allows
}
```

**Break it on purpose.** Send a message that isn't an order:

```bash
cd capstone/infra       # from the top of the repository
terraform output orders
aws sqs send-message --queue-url QUEUE_URL --message-body "not an order" --region us-east-1
```

Use the `url` under `queue`. The function fails, the message stays hidden for three minutes, and then it is tried again. After about ten minutes it is in the failed queue. Read it there, with the `url` under `failed_queue`:

```bash
aws sqs receive-message --queue-url FAILED_QUEUE_URL --visibility-timeout 0 --region us-east-1
```

**What to do with failed orders**

| The reason | Do this |
|---|---|
| A bug or an outage, and you have fixed it | Send the orders back to be tried again |
| The message is broken, like ours | Delete it |

Send everything back, with the `arn` under `failed_queue`:

```bash
aws sqs start-message-move-task --source-arn FAILED_QUEUE_ARN --region us-east-1
```

Delete **everything** in the failed queue. You can't undo this:

```bash
aws sqs purge-queue --queue-url FAILED_QUEUE_URL --region us-east-1
```

In module 12 you add an alarm that emails you when this queue isn't empty.

**If you are stopping here,** destroy `platform`, then `infra`. Also delete the `api_image_tag` line from `platform/envs/dev.tfvars`, because the registry and its image go too.

```bash
cd capstone/platform    # from the top of the repository
terraform destroy -var-file=envs/dev.tfvars
cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

**Read more:** [Dead-letter queues](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-dead-letter-queues.html)

---

[← Module 10](10-app-on-kubernetes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-domain-security-monitoring.md)
