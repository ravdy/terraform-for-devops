# Terraform on AWS: beginner to advanced

Build the complete infrastructure of an online store on AWS with Terraform, one concept at a time.

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](guide/images/online-store-architecture.png)

This is the reference guide and the code for the course. Every lecture has its own section, with the explanation in short form, the commands to run, the result to expect, and links to the official documentation.

**New here?** Start with [lecture 1.3, Set up and get the most from this course](guide/01-start-here.md#13-set-up-and-get-the-most-from-this-course).
**Looking for a command?** See the [command reference](guide/command-reference.md).
**Have a domain name?** You don't need one, but you can [use it](guide/optional-domain.md).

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
| An AWS account used only for learning, with a budget alert. For a new one, choose [Sign up for AWS (advanced)](https://docs.aws.amazon.com/accounts/latest/reference/sign-up-for-aws.html). | | Module 2 |
| [kubectl](https://kubernetes.io/docs/tasks/tools/) | 1.35 to 1.37 | Module 9 |
| [Docker](https://docs.docker.com/get-started/get-docker/) | Any recent version | Module 11 |
| Optional: a [domain name](guide/optional-domain.md) | | Module 12 |
| A [GitHub](https://github.com) account | | Module 13 |
| An [HCP Terraform](https://app.terraform.io) account | | Lecture 13.5 |

On Windows, run the `bash` commands in Git Bash, which comes with Git.

## What it costs

**The complete course costs about $5 to $10 in AWS charges, if you do it properly.** Properly means: delete the resources once you have used each service. Every lab ends with the command for it. Here is our estimate for each module:

| Module | What is running | Hours | Per hour | Cost |
|---|---|---|---|---|
| 1 | Files on your own computer | - | - | Nothing |
| 2 | Storage buckets | - | - | Nothing, or a few cents |
| 3 and 4 | One server | 3 | $0.02 | $0.06 |
| 5 | Network | 2 | $0.05 | $0.10 |
| 6 | Web tier: a load balancer with servers | 2 | $0.10 | $0.20 |
| 7 | Web tier, built from modules | 2 | $0.10 | $0.20 |
| 8 | Plans and tests only | - | - | Nothing |
| 9 | Kubernetes cluster, database and queue | 1.5 | $0.33 | $0.49 |
| 10 | The same, plus the store website | 3 | $0.33 | $0.99 |
| 11 | The same, plus the order service | 3.5 | $0.33 | $1.16 |
| 12 | Everything, with CloudFront and firewall | 3 | $0.36 | $1.08 |
| 13 | Everything, run by a pipeline | 3 | $0.36 | $1.08 |
| 14 | Everything, from an empty account | 3 | $0.36 | $1.08 |
| | **Total** | **26** | | **About $6.44** |

The hours are our estimate. They include the time to build and delete each lab, and assume one sitting for each module. The prices are for the Region us-east-1, from January 2027, before tax. Data transfer and usage charges add a little.

**You don't need a domain name.** You open the store at the address of its AWS load balancer, over plain HTTP. An address of your own and HTTPS for it are [an optional step](guide/optional-domain.md):

| Optional extra | Cost |
|---|---|
| A domain name | Depends on the name and the seller. A .com is often $10 to $15 a year. |
| Its DNS zone | $0.50 a month while you keep it |

**The AWS Free Tier.** New AWS customers get [$100 in credits, and can earn up to $100 more](https://aws.amazon.com/free/) by trying out key services. That is more than this course needs. You choose one of two plans:

| Plan | Good to know |
|---|---|
| Free plan | You aren't charged. It offers only some services, and ends after 6 months or when the credits run out. Check that it includes the ones you need, such as EKS. |
| Paid plan | All services. Your credits are used first, and after that you pay for what you use. |

**Other free options**

- Module 1 needs no AWS account.
- You can watch the expensive modules without building along, and run the [tests that need no AWS account](guide/08-environments-and-quality.md#87-test-without-aws).

## Get the files

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
mkdir practice      # your own code goes here. Git ignores this folder.
```

Use `git clone`, as shown in [lecture 1.3](guide/01-start-here.md#13-set-up-and-get-the-most-from-this-course). You need Git later in the course anyway, and `git pull` gets you the newest version of these files.

| Folder | What it holds |
|---|---|
| [guide](guide) | One page for each module, with a section for each lecture |
| [labs](labs) | The finished code of the labs. The number is the module. |
| [capstone](capstone) | The complete online store: modules, dev and prod, and all its layers |
| [.github/workflows](.github/workflows) | The deployment pipeline from module 13 |

## Course outline

The course has 102 lectures in 14 modules.

### [Module 1: Start here](guide/01-start-here.md)

- [1.1 About this course](guide/01-start-here.md#11-about-this-course)
- [1.2 What you need and what it costs](guide/01-start-here.md#12-what-you-need-and-what-it-costs)
- [1.3 Set up and get the most from this course](guide/01-start-here.md#13-set-up-and-get-the-most-from-this-course)
- [1.4 What is infrastructure as code?](guide/01-start-here.md#14-what-is-infrastructure-as-code)
- [1.5 How Terraform works](guide/01-start-here.md#15-how-terraform-works)
- [1.6 The Terraform workflow](guide/01-start-here.md#16-the-terraform-workflow)
- [1.7 Recap and practice](guide/01-start-here.md#17-recap-and-practice)

### [Module 2: Your first resource](guide/02-first-resource.md)

- [2.1 How Terraform signs in to AWS](guide/02-first-resource.md#21-how-terraform-signs-in-to-aws)
- [2.2 Write your first resource](guide/02-first-resource.md#22-write-your-first-resource)
- [2.3 Read a plan like an engineer](guide/02-first-resource.md#23-read-a-plan-like-an-engineer)
- [2.4 Update in place or replace](guide/02-first-resource.md#24-update-in-place-or-replace)
- [2.5 Recap and practice](guide/02-first-resource.md#25-recap-and-practice)

### [Module 3: The Terraform language](guide/03-terraform-language.md)

- [3.1 Connect blocks with references](guide/03-terraform-language.md#31-connect-blocks-with-references)
- [3.2 Pin your versions](guide/03-terraform-language.md#32-pin-your-versions)
- [3.3 Read what already exists](guide/03-terraform-language.md#33-read-what-already-exists)
- [3.4 Input variables](guide/03-terraform-language.md#34-input-variables)
- [3.5 Name a value once with locals](guide/03-terraform-language.md#35-name-a-value-once-with-locals)
- [3.6 Show results with outputs](guide/03-terraform-language.md#36-show-results-with-outputs)
- [3.7 Describe inputs with types](guide/03-terraform-language.md#37-describe-inputs-with-types)
- [3.8 Refuse bad input](guide/03-terraform-language.md#38-refuse-bad-input)
- [3.9 Recap and practice](guide/03-terraform-language.md#39-recap-and-practice)

### [Module 4: State](guide/04-state.md)

- [4.1 What state is for](guide/04-state.md#41-what-state-is-for)
- [4.2 Share and lock state](guide/04-state.md#42-share-and-lock-state)
- [4.3 Find a resource by its address](guide/04-state.md#43-find-a-resource-by-its-address)
- [4.4 Find and fix drift](guide/04-state.md#44-find-and-fix-drift)
- [4.5 Bring existing resources in](guide/04-state.md#45-bring-existing-resources-in)
- [4.6 Rename without destroying](guide/04-state.md#46-rename-without-destroying)
- [4.7 Let go of a resource](guide/04-state.md#47-let-go-of-a-resource)
- [4.8 Keep secrets out of state](guide/04-state.md#48-keep-secrets-out-of-state)
- [4.9 Recap and practice](guide/04-state.md#49-recap-and-practice)

### [Module 5: Dynamic code, with a VPC](guide/05-dynamic-code.md)

- [5.1 How Terraform finds the order](guide/05-dynamic-code.md#51-how-terraform-finds-the-order)
- [5.2 Copies with count](guide/05-dynamic-code.md#52-copies-with-count)
- [5.3 Copies with for_each](guide/05-dynamic-code.md#53-copies-with-for_each)
- [5.4 Calculate, don't type](guide/05-dynamic-code.md#54-calculate-dont-type)
- [5.5 Shape your data](guide/05-dynamic-code.md#55-shape-your-data)
- [5.6 One switch, two designs](guide/05-dynamic-code.md#56-one-switch-two-designs)
- [5.7 Chain your resources](guide/05-dynamic-code.md#57-chain-your-resources)
- [5.8 Recap and practice](guide/05-dynamic-code.md#58-recap-and-practice)

### [Module 6: Control how resources change, with a web tier](guide/06-control-changes.md)

- [6.1 Break a dependency cycle](guide/06-control-changes.md#61-break-a-dependency-cycle)
- [6.2 Generate files from templates](guide/06-control-changes.md#62-generate-files-from-templates)
- [6.3 Write IAM policies in HCL](guide/06-control-changes.md#63-write-iam-policies-in-hcl)
- [6.4 Optional nested blocks](guide/06-control-changes.md#64-optional-nested-blocks)
- [6.5 Replace without downtime](guide/06-control-changes.md#65-replace-without-downtime)
- [6.6 Share control with AWS](guide/06-control-changes.md#66-share-control-with-aws)
- [6.7 Recap and practice](guide/06-control-changes.md#67-recap-and-practice)

### [Module 7: Modules](guide/07-modules.md)

- [7.1 Your first module](guide/07-modules.md#71-your-first-module)
- [7.2 Move code into a module](guide/07-modules.md#72-move-code-into-a-module)
- [7.3 Design a good interface](guide/07-modules.md#73-design-a-good-interface)
- [7.4 Connect modules](guide/07-modules.md#74-connect-modules)
- [7.5 One module, many times](guide/07-modules.md#75-one-module-many-times)
- [7.6 Use public modules safely](guide/07-modules.md#76-use-public-modules-safely)
- [7.7 Recap and practice](guide/07-modules.md#77-recap-and-practice)

### [Module 8: Environments and quality](guide/08-environments-and-quality.md)

- [8.1 Dev and prod from the same code](guide/08-environments-and-quality.md#81-dev-and-prod-from-the-same-code)
- [8.2 When to use workspaces](guide/08-environments-and-quality.md#82-when-to-use-workspaces)
- [8.3 Stop bad changes early](guide/08-environments-and-quality.md#83-stop-bad-changes-early)
- [8.4 Watch without blocking](guide/08-environments-and-quality.md#84-watch-without-blocking)
- [8.5 Find mistakes without running](guide/08-environments-and-quality.md#85-find-mistakes-without-running)
- [8.6 Test your modules](guide/08-environments-and-quality.md#86-test-your-modules)
- [8.7 Test without AWS](guide/08-environments-and-quality.md#87-test-without-aws)
- [8.8 Debug like a professional](guide/08-environments-and-quality.md#88-debug-like-a-professional)
- [8.9 Recap and practice](guide/08-environments-and-quality.md#89-recap-and-practice)

### [Module 9: Larger modules, with EKS](guide/09-larger-modules.md)

- [9.1 Read provider documentation](guide/09-larger-modules.md#91-read-provider-documentation)
- [9.2 Hidden dependencies](guide/09-larger-modules.md#92-hidden-dependencies)
- [9.3 Flexible settings](guide/09-larger-modules.md#93-flexible-settings)
- [9.4 Use outputs outside Terraform](guide/09-larger-modules.md#94-use-outputs-outside-terraform)
- [9.5 Recap and practice](guide/09-larger-modules.md#95-recap-and-practice)

### [Module 10: Several providers, with Kubernetes and Helm](guide/10-several-providers.md)

- [10.1 Split state into layers](guide/10-several-providers.md#101-split-state-into-layers)
- [10.2 Set up a provider from live data](guide/10-several-providers.md#102-set-up-a-provider-from-live-data)
- [10.3 Reuse one module for every app](guide/10-several-providers.md#103-reuse-one-module-for-every-app)
- [10.4 Install software with Terraform](guide/10-several-providers.md#104-install-software-with-terraform)
- [10.5 Upload a folder](guide/10-several-providers.md#105-upload-a-folder)
- [10.6 Roll out on change](guide/10-several-providers.md#106-roll-out-on-change)
- [10.7 Destroy in the right order](guide/10-several-providers.md#107-destroy-in-the-right-order)
- [10.8 Recap and practice](guide/10-several-providers.md#108-recap-and-practice)

### [Module 11: Safe data and new modules, with RDS, SQS and Lambda](guide/11-safe-data.md)

- [11.1 Extend a module safely](guide/11-safe-data.md#111-extend-a-module-safely)
- [11.2 Protect what you can't lose](guide/11-safe-data.md#112-protect-what-you-cant-lose)
- [11.3 Passwords that never reach state](guide/11-safe-data.md#113-passwords-that-never-reach-state)
- [11.4 Feature switches](guide/11-safe-data.md#114-feature-switches)
- [11.5 Generate JSON](guide/11-safe-data.md#115-generate-json)
- [11.6 Write a module from scratch](guide/11-safe-data.md#116-write-a-module-from-scratch)
- [11.7 Package and deploy code](guide/11-safe-data.md#117-package-and-deploy-code)
- [11.8 Force a replacement](guide/11-safe-data.md#118-force-a-replacement)
- [11.9 Run a task after apply](guide/11-safe-data.md#119-run-a-task-after-apply)
- [11.10 Recap and practice](guide/11-safe-data.md#1110-recap-and-practice)

### [Module 12: Advanced patterns, with CloudFront and alarms](guide/12-advanced-patterns.md)

- [12.1 Apply in two steps](guide/12-advanced-patterns.md#121-apply-in-two-steps)
- [12.2 Values known only after apply](guide/12-advanced-patterns.md#122-values-known-only-after-apply)
- [12.3 Resources that only wait](guide/12-advanced-patterns.md#123-resources-that-only-wait)
- [12.4 Work in two Regions](guide/12-advanced-patterns.md#124-work-in-two-regions)
- [12.5 One map, many sites](guide/12-advanced-patterns.md#125-one-map-many-sites)
- [12.6 Blocks from a list](guide/12-advanced-patterns.md#126-blocks-from-a-list)
- [12.7 Flatten nested data](guide/12-advanced-patterns.md#127-flatten-nested-data)
- [12.8 Recap and practice](guide/12-advanced-patterns.md#128-recap-and-practice)

### [Module 13: Run Terraform in a team](guide/13-team.md)

- [13.1 Organize a real repository](guide/13-team.md#131-organize-a-real-repository)
- [13.2 Apply exactly what you reviewed](guide/13-team.md#132-apply-exactly-what-you-reviewed)
- [13.3 Terraform in CI/CD](guide/13-team.md#133-terraform-in-cicd)
- [13.4 Rules for every plan](guide/13-team.md#134-rules-for-every-plan)
- [13.5 Terraform as a service](guide/13-team.md#135-terraform-as-a-service)
- [13.6 Find unmanaged resources](guide/13-team.md#136-find-unmanaged-resources)
- [13.7 Upgrade safely](guide/13-team.md#137-upgrade-safely)
- [13.8 Recap and practice](guide/13-team.md#138-recap-and-practice)

### [Module 14: Finish](guide/14-finish.md)

- [14.1 Final project: build the online store](guide/14-finish.md#141-final-project-build-the-online-store)
- [14.2 Clean up and next steps](guide/14-finish.md#142-clean-up-and-next-steps)

## Final project

In [module 14](guide/14-finish.md) you build the online store yourself, from an empty account. You write the root configuration, connect your modules layer by layer, and check each layer against the guide. The finished code in [capstone](capstone) is there to compare with.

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

This is teaching code. It is checked with `terraform validate` and module tests, and the development environment ran in a real AWS account in January 2027, while the lectures were recorded. The production settings and [the domain steps](guide/optional-domain.md) have not been run there. Before you use it for real work, know that:

- The GitHub apply role has administrator access.
- The edge layer expects `infra` and `platform` in us-east-1.
- Without a domain, the load balancers use plain HTTP, and the firewall protects only the CloudFront addresses.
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
| Random provider | 3.9.1 |
| Time provider | 0.14.2 |
| Conftest | 0.71.1 |
| Kubernetes on EKS | 1.36 |
