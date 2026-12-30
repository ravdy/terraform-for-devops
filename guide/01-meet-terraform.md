[Course home](../README.md) · [Command reference](command-reference.md) · [Module 2 →](02-first-resource.md)

# Module 1: Meet Terraform

This module explains what Terraform is and what happens at each stage. There is no lab, so there is nothing to pay for.

**Lectures**

- [1.1 Welcome, and what you will build](#11-welcome-and-what-you-will-build)
- [1.2 What is infrastructure as code?](#12-what-is-infrastructure-as-code)
- [1.3 What is Terraform?](#13-what-is-terraform)
- [1.4 The stages of Terraform](#14-the-stages-of-terraform)

## 1.1 Welcome, and what you will build

**New idea: cloud infrastructure.** The networks, servers, storage and databases that an app runs on.

By the end of the course you will have built this on AWS, and all of it as code:

```mermaid
flowchart TB
  user([Customers]) --> cf["Route 53, WAF and CloudFront<br/>your domain, firewall, HTTPS"]
  subgraph vpc["VPC, your private network"]
    alb1["Load balancer"] --> pages["Store pages<br/>pods on EKS"]
    alb1 --> api["Order service<br/>pods on EKS"]
    alb2["Load balancer"] --> ec2["Back office<br/>EC2 servers, Auto Scaling"]
    api --> rds[("PostgreSQL<br/>no route to the internet")]
  end
  subgraph proc["Order processing"]
    sqs["SQS<br/>order queue"] --> fn["Lambda<br/>writes the receipt"]
    sqs -. after 3 failed tries .-> dlq["Failed orders"]
    fn --> s3["S3<br/>receipts"]
    fn --> sns["SNS<br/>email to the shop team"]
  end
  cf --> alb1
  cf --> alb2
  api --> sqs
```

It is an online store. A customer orders a product, the order service saves the order in the database and puts it in a queue, and a function then writes the receipt and tells the shop team.

| Modules | What you do |
|---|---|
| 1 to 4 | Learn the basics: the workflow, the language and state |
| 5 and 6 | Build a network and a load-balanced group of servers |
| 7 and 8 | Turn them into reusable modules, then add environments and tests |
| 9 and 10 | Create a Kubernetes cluster and run an app on it |
| 11 and 12 | Add a database, secrets, your own image, an order queue, a domain, a firewall and alerts |
| 13 | Deploy everything from an empty account, automate it, and remove it |

You need a computer you can install software on, an AWS account used only for learning, and some comfort with typing commands. You don't need to know Terraform or Kubernetes.

## 1.2 What is infrastructure as code?

**New idea: declarative code.** You describe the result you want, not the steps to get there.

Creating servers by clicking in the console has three problems. It is slow to repeat, it is easy to get slightly wrong, and it leaves no record of what changed. Infrastructure as code replaces the clicks with a text file:

```hcl
resource "aws_instance" "web" {
  instance_type = "t3.micro"
}
```

This says: I want one small server, and I call it `web`. It is a shortened example. A real server also needs an image, which you add in lecture 3.3.

| Style | You write | If you run it twice |
|---|---|---|
| Imperative, such as a shell script | The steps: create a server | You may get two servers |
| Declarative, such as Terraform | The result: one server exists | Nothing happens, because it already exists |

If you have one server and need three, you change the number to three. Terraform sees that one exists and adds two.

**Remember:** you describe what you want, and Terraform works out how to get there.

**Read more:** [What is Terraform?](https://developer.hashicorp.com/terraform/intro)

## 1.3 What is Terraform?

**New idea: provider.** The plugin that lets Terraform talk to one service, such as AWS.

Terraform has three main parts:

| Part | What it does |
|---|---|
| **Core** | The program you install. It reads your files, compares them with what exists, and decides what to do. |
| **Providers** | Plugins that know how to talk to AWS, Kubernetes, GitHub and many others. Terraform downloads the ones you ask for. |
| **State** | Terraform's record of what it built. It connects your code with the real things in your account. |

Here is what Terraform does in three situations:

| Your code | State | Result |
|---|---|---|
| One bucket | Empty | Creates the bucket |
| One bucket | One bucket | Nothing to do |
| No bucket | One bucket | Plans to delete the bucket |

How it compares with other tools:

- **CloudFormation** is AWS's own tool. Terraform uses one language for AWS and for many other services.
- **Ansible** mostly configures software on machines that already exist. Terraform mostly creates the machines.
- **OpenTofu** is an open source version made from older Terraform code. Most of this course applies to it too, but the code here is checked with Terraform only.

**Read more:** [Providers](https://developer.hashicorp.com/terraform/language/providers) · [State](https://developer.hashicorp.com/terraform/language/state)

## 1.4 The stages of Terraform

**New idea: the Terraform workflow.** Write, init, plan, apply, destroy.

```mermaid
flowchart LR
  write --> init --> plan --> apply --> destroy
  apply -- change the code --> write
```

| Stage | Command | What happens | Changes AWS? |
|---|---|---|---|
| Write | | You describe what you want in `.tf` files | No |
| Init | `terraform init` | Downloads providers and modules, and connects to the state | No |
| Plan | `terraform plan` | Shows what would be created, changed or deleted | No |
| Apply | `terraform apply` | Shows the plan, asks for `yes`, then makes the changes | **Yes** |
| Destroy | `terraform destroy` | Shows a plan, asks for `yes`, then deletes everything in this project | **Yes** |

Two helpers you will use all the time:

```bash
terraform fmt        # tidies the layout of your files
terraform validate   # finds mistakes without contacting AWS
```

**Always read the plan.** Most Terraform accidents happen because nobody read it.

**Read more:** [The core workflow](https://developer.hashicorp.com/terraform/intro/core-workflow) · [All commands](https://developer.hashicorp.com/terraform/cli/commands)

---

[Course home](../README.md) · [Command reference](command-reference.md) · [Module 2 →](02-first-resource.md)
