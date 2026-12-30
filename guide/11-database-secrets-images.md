[← Module 10](10-app-on-kubernetes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-domain-security-monitoring.md)

# Module 11: Database, secrets and images

You add a PostgreSQL database that only the app can reach, and an app that you package yourself.

**Code:** [modules/database](../capstone/modules/database), [infra](../capstone/infra), [platform](../capstone/platform) and [app](../capstone/app) · **Cost:** the dev database costs about $0.40 a day, and is already part of `capstone/infra`

**Before you start:** `capstone/infra` and `capstone/platform` must be running. You also need [Docker](https://docs.docker.com/get-started/get-docker/) for lecture 11.4.

**Lectures**

- [11.1 A private home for the database](#111-a-private-home-for-the-database)
- [11.2 Create a PostgreSQL database](#112-create-a-postgresql-database)
- [11.3 Keep the password out of Terraform](#113-keep-the-password-out-of-terraform)
- [11.4 Store your own container image](#114-store-your-own-container-image)
- [11.5 Connect the app to the database](#115-connect-the-app-to-the-database)
- [11.6 Back up and restore](#116-back-up-and-restore)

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

The app in [capstone/app](../capstone/app) is one short Python file that counts visits and saves the count in the database. Its image goes to ECR. From [registry.tf](../capstone/infra/registry.tf):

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

The pod may read one secret and nothing else. From [api.tf](../capstone/platform/api.tf):

```hcl
data "aws_iam_policy_document" "read_db_secret" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [local.infra.database.secret_arn]
  }
}
```

The Deployment tells the app where to look. Its environment variables hold the secret's address, never the secret:

```hcl
              DB_SECRET_ARN = local.infra.database.secret_arn
```

The app asks for the password each time it connects, so a changed password needs no action from you.

**Switch the API on.** Add this line to `capstone/platform/envs/dev.tfvars`:

```hcl
api_image_tag = "v1"
```

```bash
cd ../platform
terraform apply -var-file=envs/dev.tfvars      # 7 to add
terraform output store_url
```

Open the store and refresh it. The number of visits goes up. Now prove that the number is in the database, by deleting the pods:

```bash
kubectl delete pods -n store -l app=store-api
kubectl get pods -n store
```

Kubernetes starts new pods, and the count carries on.

**If the number doesn't appear,** look at the app's log:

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

**If you are stopping here,** destroy `platform`, then `infra`. Also delete the `api_image_tag` line from `platform/envs/dev.tfvars`, because the registry and its image go too.

```bash
cd capstone/platform    # from the top of the repository
terraform destroy -var-file=envs/dev.tfvars
cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

**Read more:** [Point-in-time recovery](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PIT.html) · [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)

---

[← Module 10](10-app-on-kubernetes.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 12 →](12-domain-security-monitoring.md)
