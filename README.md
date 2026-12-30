# Terraform on AWS: beginner to advanced

Build the complete infrastructure of an online store on AWS with Terraform, one concept at a time.

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](guide/images/online-store-architecture.png)

This is the reference guide and the code for the course. Every lecture has its own section, with the explanation in short form, the commands to run, the result to expect, and links to the official documentation.

**New here?** Start with [lecture 1.3, Set up and get the most from this course](guide/01-start-here.md#13-set-up-and-get-the-most-from-this-course).
**Looking for a command?** See the [command reference](guide/command-reference.md).

## What you will be able to do

- Write Terraform code that other engineers can read, reuse and trust
- Read a plan, and know what will change before it changes
- Manage state safely, alone and in a team
- Build your own modules, test them, and use them for development and production
- Run Terraform with several providers: AWS, Kubernetes and Helm
- Deploy through GitHub Actions, with rules that stop unsafe changes

## Who this course is for

Cloud engineers, DevOps engineers and system administrators who know the main AWS services and want to manage them as code. You don't need any Terraform experience.

## What you need

**To know first:** basic Linux commands and the main AWS services. Basic Kubernetes helps from module 9.

| Tool or account | Version | From |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/install) | 1.17 or later in the 1 series | Module 1 |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) | 2.32.0 or later | Module 1 |
| [VS Code](https://code.visualstudio.com), with the HashiCorp Terraform extension | Any recent version | Module 1 |
| [Git](https://git-scm.com/downloads) | Any recent version | Module 1 |
| An AWS account used only for learning, with a budget alert | | Module 2 |
| [kubectl](https://kubernetes.io/docs/tasks/tools/) | 1.35 to 1.37 | Module 9 |
| [Docker](https://docs.docker.com/get-started/get-docker/) | Any recent version | Module 11 |
| A domain name | | Module 12 |
| A [GitHub](https://github.com) account | | Module 13 |
| An [HCP Terraform](https://app.terraform.io) account | | Lecture 13.5 |

On Windows, run the `bash` commands in Git Bash, which comes with Git.

## What it costs

**Most labs cost money for every hour they run. Destroy each one on the day you build it.**

| What is running | About, per hour |
|---|---|
| Module 1: files on your own computer | Nothing |
| Module 2: a bucket | Nothing, or a few cents |
| Modules 3 and 4: one server | $0.02 |
| Module 5: network | $0.05 |
| Modules 6 to 8: web tier | $0.10 |
| Modules 9 to 11: with the cluster, database and queue | $0.33 |
| Modules 12 to 14: everything | $0.36, or about $8.50 for a full day |

These are estimates for us-east-1, based on prices from December 2026. Data transfer and usage charges add a little. A domain name, a DNS zone ($0.50 a month) and a stored secret ($0.40 a month) are extra.

**Free options**

- Module 1 needs no AWS account.
- New AWS customers get [$100 in credits, and can earn up to $100 more](https://aws.amazon.com/free/).
- You can watch the expensive modules without building along, and run the tests that need no AWS account (module 8).

## Get the files

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
mkdir practice      # your own code goes here. Git ignores this folder.
```

New to Git? Choose **Code**, then **Download ZIP**, at the top of [this page](https://github.com/ravdy/terraform-for-devops), and unzip it.

| Folder | What it holds |
|---|---|
| [guide](guide) | One page for each module, with a section for each lecture |
| [labs](labs) | The finished code of the labs. The number is the module. |
| [capstone](capstone) | The complete online store: modules, dev and prod, and all its layers |
| [.github/workflows](.github/workflows) | The deployment pipeline from module 13 |

## Course outline

The course has 102 lectures in 14 modules.

The guide pages for modules 2 to 14 are being updated to this outline. Each lecture gets its link when its page is ready.

### [Module 1: Start here](guide/01-start-here.md)

- [1.1 About this course](guide/01-start-here.md#11-about-this-course)
- [1.2 What you need and what it costs](guide/01-start-here.md#12-what-you-need-and-what-it-costs)
- [1.3 Set up and get the most from this course](guide/01-start-here.md#13-set-up-and-get-the-most-from-this-course)
- [1.4 What is infrastructure as code?](guide/01-start-here.md#14-what-is-infrastructure-as-code)
- [1.5 How Terraform works](guide/01-start-here.md#15-how-terraform-works)
- [1.6 The Terraform workflow](guide/01-start-here.md#16-the-terraform-workflow)
- [1.7 Recap and practice](guide/01-start-here.md#17-recap-and-practice)

### Module 2: Your first resource

- 2.1 How Terraform signs in to AWS
- 2.2 Write your first resource
- 2.3 Read a plan like an engineer
- 2.4 Update in place or replace
- 2.5 Recap and practice

### Module 3: The Terraform language

- 3.1 Connect blocks with references
- 3.2 Pin your versions
- 3.3 Read what already exists
- 3.4 Input variables
- 3.5 Name a value once with locals
- 3.6 Show results with outputs
- 3.7 Describe inputs with types
- 3.8 Refuse bad input
- 3.9 Recap and practice

### Module 4: State

- 4.1 What state is for
- 4.2 Share and lock state
- 4.3 Find a resource by its address
- 4.4 Find and fix drift
- 4.5 Bring existing resources in
- 4.6 Rename without destroying
- 4.7 Let go of a resource
- 4.8 Keep secrets out of state
- 4.9 Recap and practice

### Module 5: Dynamic code, with a VPC

- 5.1 How Terraform finds the order
- 5.2 Copies with count
- 5.3 Copies with for_each
- 5.4 Calculate, don't type
- 5.5 Shape your data
- 5.6 One switch, two designs
- 5.7 Chain your resources
- 5.8 Recap and practice

### Module 6: Control how resources change, with a web tier

- 6.1 Break a dependency cycle
- 6.2 Generate files from templates
- 6.3 Write IAM policies in HCL
- 6.4 Optional nested blocks
- 6.5 Replace without downtime
- 6.6 Share control with AWS
- 6.7 Recap and practice

### Module 7: Modules

- 7.1 Your first module
- 7.2 Move code into a module
- 7.3 Design a good interface
- 7.4 Connect modules
- 7.5 One module, many times
- 7.6 Use public modules safely
- 7.7 Recap and practice

### Module 8: Environments and quality

- 8.1 Dev and prod from the same code
- 8.2 When to use workspaces
- 8.3 Stop bad changes early
- 8.4 Watch without blocking
- 8.5 Find mistakes without running
- 8.6 Test your modules
- 8.7 Test without AWS
- 8.8 Debug like a professional
- 8.9 Recap and practice

### Module 9: Larger modules, with EKS

- 9.1 Read provider documentation
- 9.2 Hidden dependencies
- 9.3 Flexible settings
- 9.4 Use outputs outside Terraform
- 9.5 Recap and practice

### Module 10: Several providers, with Kubernetes and Helm

- 10.1 Split state into layers
- 10.2 Set up a provider from live data
- 10.3 Reuse one module for every app
- 10.4 Install software with Terraform
- 10.5 Upload a folder
- 10.6 Roll out on change
- 10.7 Destroy in the right order
- 10.8 Recap and practice

### Module 11: Safe data and new modules, with RDS, SQS and Lambda

- 11.1 Extend a module safely
- 11.2 Protect what you can't lose
- 11.3 Passwords that never reach state
- 11.4 Feature switches
- 11.5 Generate JSON
- 11.6 Write a module from scratch
- 11.7 Package and deploy code
- 11.8 Force a replacement
- 11.9 Run a task after apply
- 11.10 Recap and practice

### Module 12: Advanced patterns, with a domain, CloudFront and alarms

- 12.1 Apply in two steps
- 12.2 Values known only after apply
- 12.3 Resources that only wait
- 12.4 Work in two Regions
- 12.5 One map, many sites
- 12.6 Blocks from a list
- 12.7 Flatten nested data
- 12.8 Recap and practice

### Module 13: Run Terraform in a team

- 13.1 Organize a real repository
- 13.2 Apply exactly what you reviewed
- 13.3 Terraform in CI/CD
- 13.4 Rules for every plan
- 13.5 Terraform as a service
- 13.6 Find unmanaged resources
- 13.7 Upgrade safely
- 13.8 Recap and practice

### Module 14: Finish

- 14.1 Final project: build the online store
- 14.2 Clean up and next steps

## Final project

In module 14 you build the online store yourself, from an empty account. You write the root configuration, connect your modules layer by layer, and check each layer against the guide. The finished code in [capstone](capstone) is there to compare with.

## Stuck?

1. Read the first error line slowly. Terraform usually names the file and the line.
2. Check that you are in the right folder, and that `terraform init` has run there.
3. Look at the section of your lecture, and compare your code with [labs](labs).
4. Still stuck? Ask in the Udemy Q&A. Send the lecture number, the command you ran and the full error message. Remove account numbers, passwords and keys first.

## Practice safely

- Use an AWS account that holds nothing important.
- Never put passwords, keys or state files in Git.
- Read every plan before you type `yes`.
- Delete what costs money, and look at your bill the next day.

This is teaching code. It is checked with `terraform validate` and module tests, but it has not yet been applied to a real AWS account from start to finish. Before you use it for real work, know that:

- The GitHub apply role has administrator access.
- The store has no sign-in and takes no payment. Anybody who can open it can place an order, and each order sends an email. The back office is only a placeholder page.
- The order service signs in to PostgreSQL as the database administrator.
- `cloudfront_only` allows the addresses that all CloudFront customers share. A secret header would be stricter.
- The sample app uses moving image tags. Use an exact version or digest in production.

## Versions

The code was checked with these versions in December 2026:

| Tool | Version |
|---|---|
| Terraform | 1.17.3 |
| AWS provider | 6.75.0 |
| Kubernetes provider | 3.6.0 |
| Helm provider | 3.3.0 |
| Kubernetes on EKS | 1.36 |
