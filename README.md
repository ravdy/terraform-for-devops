# Terraform on AWS: beginner to advanced

The code and reference guide for the course. Each lecture has its own section in the guide, with the explanation in short form, the commands to copy, the code, and links to the official documentation.

By the end you will have built the infrastructure of an online store on AWS, all of it as code: a VPC, load-balanced EC2 servers, S3, a Kubernetes cluster on EKS, a PostgreSQL database, an order queue with a Lambda function, a domain with HTTPS, a firewall, monitoring and a deployment pipeline.

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](guide/images/online-store-architecture.png)

[Lecture 13.1](guide/13-capstone.md#131-the-whole-system) follows one order through this picture, step by step.

**New here?** Start with [lecture 2.1, Install the tools](guide/02-first-resource.md#21-install-the-tools).
**Looking for a command?** See the [command reference](guide/command-reference.md).
**Something went wrong?** See [common errors](guide/08-environments-and-quality.md#85-when-things-go-wrong).

## Lectures

### [Module 1: Meet Terraform](guide/01-meet-terraform.md)

- [1.1 Welcome, and what you will build](guide/01-meet-terraform.md#11-welcome-and-what-you-will-build)
- [1.2 What is infrastructure as code?](guide/01-meet-terraform.md#12-what-is-infrastructure-as-code)
- [1.3 What is Terraform?](guide/01-meet-terraform.md#13-what-is-terraform)
- [1.4 The stages of Terraform](guide/01-meet-terraform.md#14-the-stages-of-terraform)

### [Module 2: Your first resource](guide/02-first-resource.md)

- [2.1 Install the tools](guide/02-first-resource.md#21-install-the-tools)
- [2.2 Prepare your AWS account](guide/02-first-resource.md#22-prepare-your-aws-account)
- [2.3 Write your first configuration](guide/02-first-resource.md#23-write-your-first-configuration)
- [2.4 Init, plan and apply](guide/02-first-resource.md#24-init-plan-and-apply)
- [2.5 Change it, then destroy it](guide/02-first-resource.md#25-change-it-then-destroy-it)

### [Module 3: The Terraform language, with EC2](guide/03-terraform-language.md)

- [3.1 How HCL is put together](guide/03-terraform-language.md#31-how-hcl-is-put-together)
- [3.2 Providers and versions](guide/03-terraform-language.md#32-providers-and-versions)
- [3.3 Launch a web server](guide/03-terraform-language.md#33-launch-a-web-server)
- [3.4 Input variables](guide/03-terraform-language.md#34-input-variables)
- [3.5 Locals and outputs](guide/03-terraform-language.md#35-locals-and-outputs)
- [3.6 Types, validation and secrets](guide/03-terraform-language.md#36-types-validation-and-secrets)

### [Module 4: State](guide/04-state.md)

- [4.1 What state is for](guide/04-state.md#41-what-state-is-for)
- [4.2 Share state in S3](guide/04-state.md#42-share-state-in-s3)
- [4.3 Look inside state](guide/04-state.md#43-look-inside-state)
- [4.4 Drift](guide/04-state.md#44-drift)
- [4.5 Import, move and remove](guide/04-state.md#45-import-move-and-remove)

### [Module 5: Build a VPC](guide/05-vpc.md)

- [5.1 Design the network](guide/05-vpc.md#51-design-the-network)
- [5.2 VPC, internet gateway and dependencies](guide/05-vpc.md#52-vpc-internet-gateway-and-dependencies)
- [5.3 Many subnets from one block](guide/05-vpc.md#53-many-subnets-from-one-block)
- [5.4 Functions and expressions](guide/05-vpc.md#54-functions-and-expressions)
- [5.5 Routing and NAT](guide/05-vpc.md#55-routing-and-nat)

### [Module 6: Load-balanced EC2](guide/06-web-tier.md)

- [6.1 Design the web tier](guide/06-web-tier.md#61-design-the-web-tier)
- [6.2 Security groups that trust each other](guide/06-web-tier.md#62-security-groups-that-trust-each-other)
- [6.3 Launch template and IAM role](guide/06-web-tier.md#63-launch-template-and-iam-role)
- [6.4 The load balancer](guide/06-web-tier.md#64-the-load-balancer)
- [6.5 Auto Scaling and safe changes](guide/06-web-tier.md#65-auto-scaling-and-safe-changes)

### [Module 7: Modules](guide/07-modules.md)

- [7.1 Why modules exist](guide/07-modules.md#71-why-modules-exist)
- [7.2 Turn the VPC into a module](guide/07-modules.md#72-turn-the-vpc-into-a-module)
- [7.3 A safe-by-default S3 module](guide/07-modules.md#73-a-safe-by-default-s3-module)
- [7.4 Connect modules together](guide/07-modules.md#74-connect-modules-together)
- [7.5 Public modules and versions](guide/07-modules.md#75-public-modules-and-versions)

### [Module 8: Environments and quality](guide/08-environments-and-quality.md)

- [8.1 Dev and prod from the same code](guide/08-environments-and-quality.md#81-dev-and-prod-from-the-same-code)
- [8.2 Catch mistakes early](guide/08-environments-and-quality.md#82-catch-mistakes-early)
- [8.3 Format, validate and lint](guide/08-environments-and-quality.md#83-format-validate-and-lint)
- [8.4 Test your modules](guide/08-environments-and-quality.md#84-test-your-modules)
- [8.5 When things go wrong](guide/08-environments-and-quality.md#85-when-things-go-wrong)

### [Module 9: Kubernetes on EKS](guide/09-eks.md)

- [9.1 Kubernetes in ten minutes](guide/09-eks.md#91-kubernetes-in-ten-minutes)
- [9.2 What EKS needs](guide/09-eks.md#92-what-eks-needs)
- [9.3 Create the cluster](guide/09-eks.md#93-create-the-cluster)
- [9.4 Nodes and add-ons](guide/09-eks.md#94-nodes-and-add-ons)
- [9.5 Connect with kubectl](guide/09-eks.md#95-connect-with-kubectl)

### [Module 10: Run an app on the cluster](guide/10-app-on-kubernetes.md)

- [10.1 Why the app gets its own state](guide/10-app-on-kubernetes.md#101-why-the-app-gets-its-own-state)
- [10.2 The Kubernetes and Helm providers](guide/10-app-on-kubernetes.md#102-the-kubernetes-and-helm-providers)
- [10.3 Give pods AWS permissions](guide/10-app-on-kubernetes.md#103-give-pods-aws-permissions)
- [10.4 Install the load balancer controller](guide/10-app-on-kubernetes.md#104-install-the-load-balancer-controller)
- [10.5 Deploy the app](guide/10-app-on-kubernetes.md#105-deploy-the-app)
- [10.6 Open it to the internet](guide/10-app-on-kubernetes.md#106-open-it-to-the-internet)

### [Module 11: Database, secrets and images](guide/11-database-secrets-images.md)

- [11.1 A private home for the database](guide/11-database-secrets-images.md#111-a-private-home-for-the-database)
- [11.2 Create a PostgreSQL database](guide/11-database-secrets-images.md#112-create-a-postgresql-database)
- [11.3 Keep the password out of Terraform](guide/11-database-secrets-images.md#113-keep-the-password-out-of-terraform)
- [11.4 Store your own container image](guide/11-database-secrets-images.md#114-store-your-own-container-image)
- [11.5 Connect the app to the database](guide/11-database-secrets-images.md#115-connect-the-app-to-the-database)
- [11.6 Back up and restore](guide/11-database-secrets-images.md#116-back-up-and-restore)
- [11.7 Take orders with a queue](guide/11-database-secrets-images.md#117-take-orders-with-a-queue)
- [11.8 Run code without servers](guide/11-database-secrets-images.md#118-run-code-without-servers)
- [11.9 Connect the queue to the function](guide/11-database-secrets-images.md#119-connect-the-queue-to-the-function)
- [11.10 Handle failed orders](guide/11-database-secrets-images.md#1110-handle-failed-orders)

### [Module 12: Domain, security and monitoring](guide/12-domain-security-monitoring.md)

- [12.1 Give the app a real name](guide/12-domain-security-monitoring.md#121-give-the-app-a-real-name)
- [12.2 Get a free certificate](guide/12-domain-security-monitoring.md#122-get-a-free-certificate)
- [12.3 Turn on HTTPS](guide/12-domain-security-monitoring.md#123-turn-on-https)
- [12.4 Serve users faster](guide/12-domain-security-monitoring.md#124-serve-users-faster)
- [12.5 Block common attacks](guide/12-domain-security-monitoring.md#125-block-common-attacks)
- [12.6 See what is happening](guide/12-domain-security-monitoring.md#126-see-what-is-happening)
- [12.7 Get told when it breaks](guide/12-domain-security-monitoring.md#127-get-told-when-it-breaks)

### [Module 13: Capstone](guide/13-capstone.md)

- [13.1 The whole system](guide/13-capstone.md#131-the-whole-system)
- [13.2 Deploy from an empty account](guide/13-capstone.md#132-deploy-from-an-empty-account)
- [13.3 Deploy from GitHub Actions](guide/13-capstone.md#133-deploy-from-github-actions)
- [13.4 Upgrade the cluster](guide/13-capstone.md#134-upgrade-the-cluster)
- [13.5 Tear it all down, and what comes next](guide/13-capstone.md#135-tear-it-all-down-and-what-comes-next)

## Get the code

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
mkdir practice      # type your own code here. Git ignores this folder.
```

On Windows, run the `bash` commands in Git Bash.

## You need

| Tool | Version | From |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/install) | 1.17 or later in the 1 series | Module 2 |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) | 2.32.0 or later | Module 2 |
| An AWS account used only for learning, with a budget alert | | Module 2 |
| [kubectl](https://kubernetes.io/docs/tasks/tools/) | 1.35 to 1.37 | Module 9 |
| [Docker](https://docs.docker.com/get-started/get-docker/) | Any recent version | Module 11 |
| A domain name | | Module 12 |

## What it costs

**Most labs cost money for every hour they run. Destroy each one when you finish it.**

| What is running | About, per hour | Destroy it with |
|---|---|---|
| Module 2: a bucket | Nothing | `terraform destroy` |
| Module 3: one server | $0.02 | `terraform destroy` |
| Module 5: network | $0.05 | `terraform destroy` |
| Modules 6 and 7: web tier | $0.10 | `terraform destroy` |
| Modules 9 to 11: `infra` and `platform` | $0.33 | [Platform first, then infra](guide/11-database-secrets-images.md#1110-handle-failed-orders) |
| Modules 12 and 13: everything | $0.36, or $8.50 a day | [Edge, platform, infra](guide/13-capstone.md#135-tear-it-all-down-and-what-comes-next) |

These are estimates for us-east-1, based on prices from December 2026. Data transfer and usage charges add a little. A domain name, a DNS zone ($0.50 a month) and a stored secret ($0.40 a month) are extra.

## What is in this repository

| Folder | Module | What it holds |
|---|---|---|
| [guide](guide) | All | One page for each module, with a section for each lecture |
| [labs/02-first-bucket](labs/02-first-bucket) | 2 | One S3 bucket |
| [labs/03-ec2-instance](labs/03-ec2-instance) | 3 | A web server with variables, locals, data sources and outputs |
| [labs/04-remote-state](labs/04-remote-state) | 4 | A state bucket, and an app that keeps its state in it |
| [labs/05-network](labs/05-network) | 5 | VPC, subnets, NAT gateway and route tables |
| [labs/06-web-tier](labs/06-web-tier) | 6 | Lab 05 plus a load balancer and an Auto Scaling group |
| [labs/07-modules](labs/07-modules) | 7 | The network, web tier and bucket, joined from modules |
| [capstone](capstone) | 7 to 13 | The complete project: modules, dev and prod, EKS, database, order queue, domain and pipeline |
| [.github/workflows](.github/workflows) | 13 | The deployment pipeline |

## Before you use this for real work

This is teaching code. It is checked with `terraform validate` and module tests, but it has not yet been applied to a real AWS account from start to finish. Read every plan before you apply it.

- The GitHub apply role has administrator access. Use it in a training account only.
- The store has no sign-in and takes no payment. Anybody who can open it can place an order, and each order sends an email. The back office is only a placeholder page, and it has no sign-in either.
- The order service signs in to PostgreSQL as the database administrator. Create a user with fewer rights for real use.
- `cloudfront_only` allows the addresses that all CloudFront customers share. A secret header would be stricter.
- The sample app uses moving image tags. Use an exact version or digest in production.
- The `domain` and `edge` projects work in us-east-1 only, because CloudFront needs its certificate and firewall there.
