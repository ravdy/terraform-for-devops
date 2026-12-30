[← Module 12](12-domain-security-monitoring.md) · [Course home](../README.md) · [Command reference](command-reference.md)

# Module 13: Capstone

You deploy the complete system from an empty account, automate it, upgrade it and remove it.

**Code:** [capstone](../capstone) · **Cost:** about $0.36 an hour, or $8.50 for a full day

**Lectures**

- [13.1 The whole system](#131-the-whole-system)
- [13.2 Deploy from an empty account](#132-deploy-from-an-empty-account)
- [13.3 Deploy from GitHub Actions](#133-deploy-from-github-actions)
- [13.4 Upgrade the cluster](#134-upgrade-the-cluster)
- [13.5 Tear it all down, and what comes next](#135-tear-it-all-down-and-what-comes-next)

## 13.1 The whole system

**New idea: repository structure.** Organizing code by how often it changes.

This is the finished store:

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](images/online-store-architecture.png)

**Follow one order.** The numbers match the picture:

| Step | What happens | Where you built it |
|---|---|---|
| 1 | The customer opens the store's address. Route 53 turns the name into an address on AWS. | [12.1](12-domain-security-monitoring.md#121-give-the-app-a-real-name) |
| 2 | The firewall, WAF, checks the request and blocks common attacks. | [12.5](12-domain-security-monitoring.md#125-block-common-attacks) |
| 3 | CloudFront answers over HTTPS. If it has a copy of the page, it sends it straight away. | [12.4](12-domain-security-monitoring.md#124-serve-users-faster) |
| 4 | Everything else goes to the store's load balancer, in the public subnets. | [10.6](10-app-on-kubernetes.md#106-open-it-to-the-internet) |
| 5 | On the cluster, one group of pods serves the store pages, and another runs the order service. | [10.5](10-app-on-kubernetes.md#105-deploy-the-app), [11.5](11-database-secrets-images.md#115-connect-the-app-to-the-database) |
| 6 | The order service saves the order in the database. The database has no route to the internet. | [11.2](11-database-secrets-images.md#112-create-a-postgresql-database) |
| 7 | It also puts the order in a queue, and the customer gets an answer without waiting for the receipt. | [11.7](11-database-secrets-images.md#117-take-orders-with-a-queue) |
| 8 | The queue hands the order to a Lambda function. After three failed tries, the order moves to the failed orders queue. | [11.9](11-database-secrets-images.md#119-connect-the-queue-to-the-function), [11.10](11-database-secrets-images.md#1110-handle-failed-orders) |
| 9 | The function saves the receipt in S3 and sends the shop team an email through SNS. | [11.8](11-database-secrets-images.md#118-run-code-without-servers) |

Staff use the other path, on the right of the network: CloudFront, a second load balancer, and the back office on [EC2 servers with Auto Scaling](06-web-tier.md). In the code, the back office is called `web`.

WAF is drawn before CloudFront because it checks each request first. In AWS, you attach it to CloudFront. The standby copy of the database exists only in production.

**How the code is organized**

| Folder | What it holds | How often it changes |
|---|---|---|
| [modules](../capstone/modules) | Seven building blocks: vpc, web, s3-bucket, eks, database, orders, pod-identity | When you improve one |
| [bootstrap](../capstone/bootstrap) | The state bucket, and the roles for GitHub Actions | Once |
| [domain](../capstone/domain) | The DNS zone and the certificate | Once, and you keep it |
| [infra](../capstone/infra) | Network, back office servers, buckets, cluster, database, order queue and image registry | Rarely |
| [platform](../capstone/platform) | Load balancer controller, store pages and order service | Often |
| [edge](../capstone/edge) | CloudFront, firewall, alarms and alerts | Sometimes |
| [app](../capstone/app) | The order service's Python code and Dockerfile. This isn't Terraform. | Often |

Each project has its own state. The `envs` folders hold the values for dev and prod.

```mermaid
flowchart LR
  bootstrap --> domain --> infra --> image[build image] --> platform --> edge
```

You build from left to right, and destroy from right to left.

**Read more:** [Style guide: repository structure](https://developer.hashicorp.com/terraform/language/style)

## 13.2 Deploy from an empty account

**New idea: saved plan.** Applying exactly what you reviewed.

If anything is still running from earlier modules, destroy it first. Start each step at the top of the repository.

**Step 1. State bucket.** Skip this if you still have the bucket from module 4 and its name is already in the files.

```bash
cd capstone/bootstrap
terraform init
terraform apply
cd ../..
BUCKET=$(terraform -chdir=capstone/bootstrap output -raw state_bucket)
grep -rl 'tfcourse-state-REPLACE_ME' capstone | while read -r f; do
  sed -i.bak "s/tfcourse-state-REPLACE_ME/$BUCKET/" "$f" && rm "$f.bak"
done
```

**Step 2. Domain.** Skip this if you kept it. Otherwise follow [lecture 12.1](12-domain-security-monitoring.md#121-give-the-app-a-real-name) and [lecture 12.2](12-domain-security-monitoring.md#122-get-a-free-certificate).

**Step 3. Infrastructure.** Check that `capstone/infra/envs/dev.tfvars` has these five lines, with your own details. Add any that are missing:

```hcl
cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
api_allowed_cidrs  = ["203.0.113.10/32"]
domain_name        = "dev.example.com"
cloudfront_only    = true
shop_email         = "you@example.com"
```

```bash
cd capstone/infra
terraform init -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars -out=dev.tfplan     # 78 to add
terraform apply dev.tfplan
```

Applying a saved plan does exactly what is in the file, and asks no question. If the state has changed in the meantime, Terraform refuses. The plan file can contain secrets, so Git ignores it here.

This takes 15 to 20 minutes. A warning from the check is expected, because the web address doesn't exist until step 6.

**Step 4. Image**

```bash
cd capstone/infra
REPO=$(terraform output -raw api_repository_url)
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/amd64 -t "$REPO:v1" ../app
docker push "$REPO:v1"
```

**Step 5. Platform.** Check that `capstone/platform/envs/dev.tfvars` has these three lines. Add any that are missing:

```hcl
domain_name     = "dev.example.com"
cloudfront_only = true
api_image_tag   = "v1"
```

```bash
cd capstone/platform
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars
```

**Step 6. Edge.** Set `domain_name` and `alert_email` in `capstone/edge/envs/dev.tfvars`:

```bash
cd capstone/edge
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars
terraform output urls
```

Confirm the two emails from SNS, one for orders and one for alarms. Then open both addresses, place an order in the store, and wait for the email about it.

**To use kubectl** with the new cluster:

```bash
aws eks update-kubeconfig --name tfcourse-dev --region us-east-1
kubectl get pods -n store
```

**Challenge.** Add a second page, `capstone/platform/site/about.html`. Deploy it and open it in your browser. Then change it, and make sure that visitors see the new version.

<details>
<summary>Show the answer</summary>

`fileset` finds the new file by itself, so you only apply `platform`:

```bash
cd capstone/platform
terraform apply -var-file=envs/dev.tfvars
```

Open `https://store.dev.example.com/about.html`. After you change the page and apply again, CloudFront still has the old copy, so clear its cache:

```bash
cd ../edge
terraform output distribution_ids
aws cloudfront create-invalidation --distribution-id STORE_DISTRIBUTION_ID --paths "/*"
```

</details>

**Read more:** [plan -out](https://developer.hashicorp.com/terraform/cli/commands/plan) · [apply a saved plan](https://developer.hashicorp.com/terraform/cli/commands/apply)

## 13.3 Deploy from GitHub Actions

**New idea: OIDC.** Signing in to AWS from a pipeline with no stored keys.

```mermaid
flowchart LR
  pr[Pull request] --> check[Checks and tests] --> plan[Plan] --> review[Review] --> merge[Merge] --> approve[Approve] --> apply[Apply]
```

GitHub gives each job a signed token that says which repository and event it comes from. AWS checks the token and gives back temporary credentials.

| Role | Can do | Works only for |
|---|---|---|
| `tfcourse-github-plan` | Read | Pull requests |
| `tfcourse-github-apply` | Everything, because this is a training account | The environment called `dev` |

**Step 1. Use your own repository.** The pipeline needs your state bucket, your ARN and your internet address in the files under `capstone`. Create a **private** repository, so that those details aren't public, and push the code to it:

```bash
git remote rename origin course
git remote add origin https://github.com/OWNER/REPO.git
git add -A
git commit -m "Use my own values"
git push -u origin main
```

**Step 2. Find your repository's subject.** This uses the [GitHub CLI](https://cli.github.com):

```bash
gh api repos/OWNER/REPO --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

Repositories created after 15 July 2026 use this longer format with ID numbers. Older ones use `repo:OWNER/REPO`.

**Step 3. Create the roles**

```bash
cd capstone/bootstrap
terraform init
terraform apply -var='github_subject_prefix=repo:OWNER@OWNER_ID/REPO@REPO_ID'
terraform output github_role_arns
```

If you used the state bucket from module 4, this folder has no state yet, so it also creates a second, empty state bucket. You can ignore it.

**Step 4. Set up GitHub.** In your repository's settings:

1. Under **Secrets and variables**, then **Actions**, then **Variables**, add `AWS_PLAN_ROLE_ARN` and `AWS_APPLY_ROLE_ARN` with the two ARNs. They aren't secret.
2. Under **Environments**, create `dev` and add yourself as a required reviewer, so that every apply waits for a person.

> On a free GitHub plan, required reviewers work only in public repositories. In a private one, every merge that changes infra applies without waiting.

**Step 5. Try it.** Change the back office's `max`, under `web_capacity`, from 4 to 5 in `capstone/infra/envs/dev.tfvars`, and open a pull request:

```bash
git switch -c more-web-servers
git commit -am "Allow five back office servers"
git push -u origin more-web-servers
gh pr create --fill
```

The workflow in [.github/workflows/terraform.yml](../.github/workflows/terraform.yml) has three jobs:

| Job | When | What it does |
|---|---|---|
| `check` | Always | Format check and module tests |
| `plan` | On a pull request | Plans `capstone/infra` for dev |
| `apply` | After a merge to `main` | Applies `capstone/infra` for dev |

`plan` and `apply` are skipped until you add the variables in step 4.

**Good to know:** the pipeline covers `infra` only. Extending it to `platform` is a good exercise. The pipeline's role then needs an access entry in the cluster, and a way to reach its API.

**Read more:** [OIDC in AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws) · [aws_iam_openid_connect_provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_openid_connect_provider)

## 13.4 Upgrade the cluster

**New idea: upgrade insights.** Finding problems before an upgrade.

**Two rules.** Go up one version at a time, and do development first.

**Step 1. Look for problems** in the EKS console, under **Upgrade insights**, or with this command:

```bash
aws eks list-insights --cluster-name tfcourse-dev --region us-east-1 \
  --query "insights[].[name,insightStatus.status]" --output table
```

**Step 2. Change one line** in `capstone/infra/envs/dev.tfvars`:

```hcl
kubernetes_version = "1.37"
```

**Step 3. Plan and apply**

```bash
cd capstone/infra       # from the top of the repository
terraform plan -var-file=envs/dev.tfvars
```

Look for `~`, update in place. **If the plan says that the cluster must be replaced, stop.** That would delete it.

```bash
terraform apply -var-file=envs/dev.tfvars
kubectl get nodes       # the VERSION column shows 1.37 when it is done
```

The control plane goes first, then the add-ons, then the nodes, one at a time. This can take half an hour or more.

**Upgrade the providers too**

```bash
terraform init -upgrade -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars
```

If the plan shows no changes, commit the new `.terraform.lock.hcl`. For a new major version, read the provider's upgrade guide first, and do it in a pull request of its own.

Upgrade little and often.

**Read more:** [Update a cluster](https://docs.aws.amazon.com/eks/latest/userguide/update-cluster.html) · [Upgrade insights](https://docs.aws.amazon.com/eks/latest/userguide/cluster-insights.html) · [Terraform upgrade guides](https://developer.hashicorp.com/terraform/language/upgrade-guides)

## 13.5 Tear it all down, and what comes next

**New idea: destroy order.** Removing the top layer first.

Start at the top of the repository, and wait for each one to finish:

```bash
cd capstone/edge
terraform destroy -var-file=envs/dev.tfvars

cd ../platform
terraform destroy -var-file=envs/dev.tfvars

cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

If you removed `infra` before `platform`, the load balancer that Kubernetes created would be left behind.

**Before you deploy again,** delete the `api_image_tag` line from `platform/envs/dev.tfvars`, or push the image first. The registry was destroyed too.

**What is still there**

| Left over | Cost | To remove it |
|---|---|---|
| `domain` | About $0.50 a month | `terraform destroy -var-file=envs/dev.tfvars` in `capstone/domain` |
| State bucket | Almost nothing | Empty it in the console, including old versions. Remove `prevent_destroy` from the code, then run `terraform destroy` in the bootstrap folder that created it. |

Delete the state bucket last, because it holds the state of everything else.

**Check that nothing is still running**

```bash
aws ec2 describe-instances --region us-east-1 \
  --filters "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].InstanceId" --output text
aws elbv2 describe-load-balancers --region us-east-1 --query "LoadBalancers[].LoadBalancerName" --output text
aws ec2 describe-nat-gateways --region us-east-1 \
  --filter "Name=state,Values=available" --query "NatGateways[].NatGatewayId" --output text
aws rds describe-db-instances --region us-east-1 --query "DBInstances[].DBInstanceIdentifier" --output text
aws eks list-clusters --region us-east-1 --query "clusters" --output text
aws sqs list-queues --region us-east-1 --queue-name-prefix tfcourse --query "QueueUrls" --output text
aws lambda list-functions --region us-east-1 \
  --query "Functions[?starts_with(FunctionName, 'tfcourse')].FunctionName" --output text
```

No output, or `None`, means that nothing was found. Look at your bill the next day too.

**What to do next**

- Let the app add pods by itself when it is busy.
- Give the app its own database user, instead of the administrator.
- Extend the pipeline to every project, and give its role only the permissions it needs.
- Look at a GitOps tool, such as [Argo CD](https://argo-cd.readthedocs.io).
- Look at the [Terraform Associate exam](https://developer.hashicorp.com/certifications). Read about HCP Terraform first, because the exam covers it and this course doesn't.
- Take one real thing that you created by hand, and import it into Terraform. Start small.

**Read more:** [HCP Terraform](https://developer.hashicorp.com/terraform/cloud-docs)

---

[← Module 12](12-domain-security-monitoring.md) · [Course home](../README.md) · [Command reference](command-reference.md)
