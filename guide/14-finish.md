[← Module 13](13-team.md) · [Course home](../README.md) · [Command reference](command-reference.md)

# Module 14: Finish

You build the complete store from an empty account, and then remove it.

**Finished code:** [capstone](../capstone) · **Cost:** about $0.36 an hour, or $8.50 for a full day

**Lectures**

- [14.1 Final project: build the online store](#141-final-project-build-the-online-store)
- [14.2 Clean up and next steps](#142-clean-up-and-next-steps)

## 14.1 Final project: build the online store

This is what you build:

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](images/online-store-architecture.png)

**What each part is, and where you learned it**

| In the picture | Built by | Learned in |
|---|---|---|
| Route 53, and HTTPS on the load balancers | Optional: `domain` | [Your own domain](optional-domain.md) |
| CloudFront and WAF | `edge` | [12.5](12-advanced-patterns.md#125-one-map-many-sites), [12.6](12-advanced-patterns.md#126-blocks-from-a-list) |
| VPC with public, private and isolated subnets | `infra`, module `vpc` | Module 5, [11.1](11-safe-data.md#111-extend-a-module-safely) |
| Back office on EC2 with Auto Scaling | `infra`, module `web` | Module 6 |
| EKS cluster | `infra`, module `eks` | Module 9 |
| Store and order service on the cluster | `platform` | Module 10, [11.4](11-safe-data.md#114-feature-switches) |
| RDS database and its secret | `infra`, module `database` | [11.2](11-safe-data.md#112-protect-what-you-cant-lose), [11.3](11-safe-data.md#113-passwords-that-never-reach-state) |
| Queues and the Lambda function | `infra`, module `orders` | [11.6](11-safe-data.md#116-write-a-module-from-scratch) to [11.9](11-safe-data.md#119-run-a-task-after-apply) |
| Buckets for pages and receipts | `infra`, module `s3-bucket` | [7.3](07-modules.md#73-design-a-good-interface), [7.5](07-modules.md#75-one-module-many-times) |
| Alarms and emails | `edge` | [12.7](12-advanced-patterns.md#127-flatten-nested-data) |

WAF is drawn before CloudFront because it checks each request first. In AWS, you attach it to CloudFront. The standby copy of the database exists only in production.

**You don't need a domain.** Without one, there is no Route 53 in your version. You open the store at the address of its load balancer, over HTTP, and at a `cloudfront.net` address, over HTTPS.

### The rules

- You get the modules, the variables and the providers. **You write the files that connect them.**
- Try each file yourself first. Look at the finished one only when you are stuck.
- Don't go to the next layer until the check of this one passes.

### Prepare

1. If anything is still running from earlier modules, destroy it.
2. Your state bucket must exist, and its name must be in the files, as in [lecture 8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code).
3. Check your values. `capstone/infra/envs/dev.tfvars` needs these three lines, with your own details:

   ```hcl
   cluster_admin_arns = ["arn:aws:iam::111122223333:user/admin"]
   api_allowed_cidrs  = ["203.0.113.10/32"]
   shop_email         = "you@example.com"
   ```

   In `capstone/platform/envs/dev.tfvars`, **delete the line `api_image_tag`** if it is there, because the image has to be built first. `capstone/edge/envs/dev.tfvars` needs your `alert_email`.

   With your own domain, also add the lines from steps 4 and 6 of [Your own domain](optional-domain.md). The numbers in this lecture are without one.

4. Make your own copy, without the three files that you will write:

```bash
mkdir -p practice/14-store      # from the top of the repository
cp -R capstone/{modules,infra,platform,edge,app} practice/14-store/
cd practice/14-store
rm infra/main.tf platform/load_balancer_controller.tf edge/waf.tf
```

> Your copy uses the same state files as `capstone`. That is fine, as long as you work only in the copy until you have destroyed everything.

### Layer 1: infra

**Write `infra/main.tf`.** It joins the modules:

| Part | It must |
|---|---|
| `locals` | Set `name` to `tfcourse-` and the environment, and `web_url` to the module's address, or to `https://web.` and the domain if there is one |
| `data "aws_acm_certificate" "this"` | Look up the certificate, only if there is a domain |
| `module "vpc"` | Have isolated subnets |
| `module "web"` | Use the network, and the certificate if there is one |
| `module "bucket"` | Make two buckets, `site` and `receipts`, from one block |
| `module "eks"` | Put the nodes in the private subnets |
| `module "database"` | Sit in the isolated subnets, accept only the cluster, and be protected only in prod |
| `module "orders"` | Get the receipts bucket and the shop's email address |
| `check "web_tier_responds"` | Warn if the back office doesn't answer with 200 |

The README of each module lists its inputs. `outputs.tf` and `registry.tf` already use your names, so `validate` tells you when one is missing:

```bash
cd infra
terraform init -backend-config=envs/dev.backend.hcl
terraform validate
terraform plan -var-file=envs/dev.tfvars -out=dev.tfplan      # 80 to add
```

**Compare before you apply.** Is it 80? If not, compare your file with the [finished main.tf](../capstone/infra/main.tf).

```bash
terraform apply dev.tfplan
```

This takes 15 to 20 minutes. A warning from the check is normal, because the web servers need a few minutes to start.

**Check it**

```bash
aws eks update-kubeconfig --region us-east-1 --name "$(terraform output -raw cluster_name)"
kubectl get nodes                                  # two nodes, both Ready
terraform output database                          # an address, and no password
```

Then confirm the email from AWS for the shop team.

### The image

```bash
REPO=$(terraform output -raw api_repository_url)
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin "${REPO%%/*}"
docker build --platform linux/amd64 -t "$REPO:v1" ../app
docker push "$REPO:v1"
```

### Layer 2: platform

**Write `platform/load_balancer_controller.tf`.** It needs two blocks:

| Part | It must |
|---|---|
| `module "lbc_identity"` | Use the module `pod-identity`, with the policy from `lbc_iam_policy.json`, for the service account `aws-load-balancer-controller` in the namespace `kube-system` |
| `helm_release "lbc"` | Install chart version 3.8.0 in the same namespace, with the four settings from [lecture 10.4](10-several-providers.md#104-install-software-with-terraform) |

Add the image to `platform/envs/dev.tfvars`:

```hcl
api_image_tag = "v1"
```

```bash
cd ../platform
terraform init -backend-config=envs/dev.backend.hcl
terraform validate
terraform apply -var-file=envs/dev.tfvars      # 25 to add
```

Compare with the [finished file](../capstone/platform/load_balancer_controller.tf).

**Check it**

```bash
kubectl get pods -n store                          # four pods, all Running
terraform output store_url                         # the address of the load balancer
```

Open the address. A new load balancer can take a few minutes before its name works everywhere. Press **Buy**. You get an order number, and an email to the shop after a few seconds.

### Layer 3: edge

**Write `edge/waf.tf`.** One firewall called `aws_wafv2_web_acl.edge`, for CloudFront, which lets requests through by default. It uses the four rule groups from [lecture 12.6](12-advanced-patterns.md#126-blocks-from-a-list), with a dynamic block.

```bash
cd ../edge
terraform init -backend-config=envs/dev.backend.hcl
terraform validate
terraform apply -var-file=envs/dev.tfvars      # 12 to add
terraform output urls
```

Compare with the [finished file](../capstone/edge/waf.tf). Confirm the email for the alarms.

**Check it**

| Do this | You should see |
|---|---|
| Open the `store` address | The same store, now through CloudFront and over HTTPS |
| Press **Buy** | The next order number |
| Open the `web` address | The back office page |
| Send the test attack from lecture 12.6 | `403` |
| Run `terraform plan -var-file=envs/dev.tfvars` in `infra` | `0 to add, 0 to change, 0 to destroy`, and no warning. The page that the check reads is listed too. |

**That's it. You have built it, from an empty account.** Take a picture of the store and the last plan, and show them to somebody.

### Go further

- Extend the pipeline from module 13 to `platform` and `edge`.
- Plan the same code for production. How do the numbers differ?
- Give the app its own database user, instead of the administrator.
- Let the cluster add pods by itself when the store is busy.

**Read more:** [Terraform documentation](https://developer.hashicorp.com/terraform/docs) · [AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 14.2 Clean up and next steps

**Destroy the last layer first.** Each layer uses the one before it. Wait for each one to finish. Use `practice/14-store` if you built your own, or `capstone` otherwise:

```bash
cd practice/14-store/edge      # from the top of the repository
terraform destroy -var-file=envs/dev.tfvars

cd ../platform
terraform destroy -var-file=envs/dev.tfvars

cd ../infra
terraform destroy -var-file=envs/dev.tfvars
```

CloudFront takes a few minutes. If you removed `infra` before `platform`, the load balancer that Kubernetes created would stay behind, as you know from [lecture 10.7](10-several-providers.md#107-destroy-in-the-right-order).

**What is still there**

| Left over | Cost | To remove it |
|---|---|---|
| `domain`, only if you used one | About $0.50 a month | See the end of [Your own domain](optional-domain.md#remove-it) |
| GitHub roles | Nothing | Set `github_subject_prefix` back to nothing: `terraform apply` in `capstone/bootstrap` without the `-var` |
| State bucket | Almost nothing | Empty it in the console, including old versions. Remove `prevent_destroy` from the code, then run `terraform destroy` in the bootstrap folder that created it. |

Delete the state bucket last, because it holds the state of everything else.

**Check that nothing still costs money**

```bash
aws ec2 describe-instances --region us-east-1 \
  --filters "Name=instance-state-name,Values=running" \
  --query "Reservations[].Instances[].InstanceId" --output text
aws elbv2 describe-load-balancers --region us-east-1 --query "LoadBalancers[].LoadBalancerName" --output text
aws ec2 describe-nat-gateways --region us-east-1 \
  --filter "Name=state,Values=available" --query "NatGateways[].NatGatewayId" --output text
aws rds describe-db-instances --region us-east-1 --query "DBInstances[].DBInstanceIdentifier" --output text
aws eks list-clusters --region us-east-1 --query "clusters" --output text
aws cloudfront list-distributions --query "DistributionList.Items[].Id" --output text
aws secretsmanager list-secrets --region us-east-1 --query "SecretList[].Name" --output text
aws s3 ls
```

No output, or `None`, means that nothing was found. Look at your bill the next day too.

**Congratulations!** You started with one text file, and ended with a complete infrastructure. You can read a plan, write modules, protect state and secrets, and run it all in a team.

**What to do next**

1. **Use it.** Take one real thing that somebody made by hand, and import it. Start small.
2. **Show it.** Put your store in a repository of your own, without your account details, and write a README.
3. **Prove it.** Look at the [Terraform Associate exam](https://developer.hashicorp.com/certifications/infrastructure-automation). Its list of topics also has HashiCorp Vault, a store for secrets, so read about that too.
4. **Go deeper.** Look at a tool that deploys to Kubernetes from Git, such as [Argo CD](https://argo-cd.readthedocs.io).

This guide stays here. Come back whenever you need a command or an example.

**Read more:** [HashiCorp tutorials](https://developer.hashicorp.com/terraform/tutorials)

---

[← Module 13](13-team.md) · [Course home](../README.md) · [Command reference](command-reference.md)
