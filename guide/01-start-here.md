[Course home](../README.md) · [Command reference](command-reference.md) · [Module 2 →](02-first-resource.md)

# Module 1: Start here

You see what you will build, set up your computer, and run Terraform for the first time.

**Finished code:** [labs/01-workflow](../labs/01-workflow) · **Cost:** nothing. This module doesn't use AWS.

**Lectures**

- [1.1 About this course](#11-about-this-course)
- [1.2 What you need and what it costs](#12-what-you-need-and-what-it-costs)
- [1.3 Set up and get the most from this course](#13-set-up-and-get-the-most-from-this-course)
- [1.4 What is infrastructure as code?](#14-what-is-infrastructure-as-code)
- [1.5 How Terraform works](#15-how-terraform-works)
- [1.6 The Terraform workflow](#16-the-terraform-workflow)
- [1.7 Recap and practice](#17-recap-and-practice)

## 1.1 About this course

By the end of the course you will have built an online store on AWS. You don't click it together in the AWS console. You describe all of it in files, and Terraform builds it:

![Architecture of the online store. Customers reach CloudFront through Route 53 and WAF. CloudFront sends them to two load balancers in the VPC: one for the store on EKS, one for the back office on EC2. The order service saves orders in an RDS database and puts them in an SQS queue. A Lambda function then writes a receipt to S3 and sends an email through SNS.](images/online-store-architecture.png)

Don't worry about the details yet. Every box in this picture is something that you will configure through Terraform. You start with one small file on your own computer, and add one building block after another.

**What you will be able to do**

- Write Terraform code that other engineers can read, reuse and trust.
- Read a plan, and know what will change before it changes.
- Work in a team: shared state, reviews, tests and a deployment pipeline.
- Find and fix problems when the code and the real infrastructure don't match.

**How it helps at work.** The whole team can see what is running, because it is written down in files. Building a second environment is a matter of minutes, not days. And when something changes, you know who changed it and why.

**Who it is for:** cloud engineers, DevOps engineers and system administrators who know the main AWS services. You don't need any Terraform experience.

| Modules | What you learn |
|---|---|
| 1 to 4 | The basics: the workflow, the language and state |
| 5 and 6 | Code that creates many resources, and control over how they change |
| 7 and 8 | Reusable modules, several environments, and tests |
| 9 to 12 | Larger projects, with several providers, secrets and advanced patterns |
| 13 | Terraform in a team: pipelines, rules and upgrades |
| 14 | The final project, which you build yourself |

## 1.2 What you need and what it costs

**What to know first**

- Basic Linux commands, such as `cd`, `ls` and `cat`.
- The main AWS services: servers (EC2), storage (S3), networks (VPC) and permissions (IAM).
- From module 9, a little Kubernetes helps. You get a short reminder there.

**Tools and accounts**

| You need | From | Cost |
|---|---|---|
| Terraform, the AWS CLI, VS Code and Git | Module 1 | Free |
| A GitHub account | Module 1 to follow along, module 13 to use it | Free |
| An AWS account used only for learning. For a new one, choose [Sign up for AWS (advanced)](https://docs.aws.amazon.com/accounts/latest/reference/sign-up-for-aws.html). | Module 2 | See below |
| kubectl, to look inside a Kubernetes cluster | Module 9 | Free |
| Docker, to build an app image | Module 11 | Free for personal use |
| Optional: a domain name | Module 12 | Extra. You can finish the whole course without one. |
| An HCP Terraform account | Lecture 13.5 | Has a free plan |

**What AWS costs**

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

**You don't need a domain name.** You open the store at the address of its AWS load balancer, over plain HTTP. An address of your own and HTTPS for it are [an optional step](optional-domain.md):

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

- You can watch the expensive modules without building along.
- Some of the tests in module 8 need no AWS account at all.

**No surprise bills.** Three habits keep you safe:

1. Set a budget alert before you create anything. You do this in lecture 2.1.
2. Destroy each lab on the day you build it.
3. Look at your bill the next day.

> A budget alert sends you an email. It does **not** stop anything that is running.

**Read more:** [AWS Free Tier](https://aws.amazon.com/free/) · [AWS Budgets](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html)

## 1.3 Set up and get the most from this course

**Step 1. Install the tools**

**Terraform** on macOS, with [Homebrew](https://brew.sh):

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

Is an older Terraform already on your Mac? Upgrade it:

```bash
brew update
brew upgrade hashicorp/tap/terraform
```

If Homebrew answers `Refusing to load formula hashicorp/tap/terraform from untrusted tap`, tell it once that you [trust this formula](https://docs.brew.sh/Tap-Trust), and upgrade again:

```bash
brew trust --formula hashicorp/tap/terraform
```

**Terraform** on Windows, in PowerShell:

```powershell
winget install HashiCorp.Terraform
```

**Terraform** on Linux: copy the commands for your distribution from the [Terraform install page](https://developer.hashicorp.com/terraform/install).

| Tool | Get it from | Good to know |
|---|---|---|
| AWS CLI version 2 | [AWS CLI install page](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) | You need 2.32.0 or later, because older versions don't have `aws login` |
| VS Code | [code.visualstudio.com](https://code.visualstudio.com) | Add the extension **HashiCorp Terraform**, and turn on **Format On Save** |
| Git | [git-scm.com](https://git-scm.com/downloads) | On Windows it also installs Git Bash. Use Git Bash for every `bash` command in this guide. |

**Step 2. Check that everything works.** Open a **new** terminal:

```bash
terraform version   # 1.17 or later in the 1 series
aws --version       # 2.32.0 or later
git --version       # any recent version
```

Each command should answer with a version number. You sign in to AWS later, in lecture 2.1.

**Step 3. Get the course files**

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
mkdir practice
```

**New to Git?** `git clone` copies the whole repository to your computer, and remembers where it came from. That is why we clone it and don't download it by hand: you use Git again in later modules, and when the guide changes, one command in this folder gets you the newest version:

```bash
git pull
```

You don't need a GitHub account to clone it. The commands are the same on macOS, Linux and Windows. On Windows, run them in Git Bash.

| Folder | What it is for |
|---|---|
| `practice` | Your own code. Git ignores this folder, so your files stay on your computer. |
| `guide` | These pages. Every lecture has a section with the same number. |
| `labs` | The finished code of each lab, to compare with yours |
| `capstone` | The complete online store |

**How to get the most from the course**

- **Type the code yourself.** You remember what you typed, not what you copied.
- **Read every plan before you say yes.** This is the most useful habit in the whole course.
- **Break things on purpose.** This is your own practice account, so it is the right place for mistakes.
- **Do the practice task** at the end of each module before you start the next one.
- **Destroy the lab** when you finish for the day.

**If it doesn't work:** "command not found" usually means that the terminal was already open during the install. Close it and open a new one.

**Read more:** [Install Terraform](https://developer.hashicorp.com/terraform/install) · [Install the AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)

## 1.4 What is infrastructure as code?

**New terms**

- **Infrastructure as code:** you describe your servers, networks and storage in text files, and a tool builds them from those files.
- **Declarative:** you describe the result you want, not the steps to get there.

Imagine that your manager asks you for a server. You open the AWS console, click through the pages, and it works. A week later they ask for the same server again, for testing. And then for three more.

| | By hand in the console | From a file |
|---|---|---|
| The second server | All the clicks again | Run the same file again, with a new name |
| Small mistakes | Easy to make, hard to see | Everybody can read the file and check it |
| Who changed what | You have to search for it | Written down in Git |
| Build it again after a disaster | From memory | From the file |

Think of a recipe. If you cook from memory, the dish comes out a little different each time. With a recipe, anybody can cook the same dish.

**Steps or result?** There are two ways to write such a file:

| Style | You write | If you run it twice |
|---|---|---|
| The steps, such as a shell script | "Create a server" | You may get two servers |
| The result (declarative), such as Terraform | "One server exists" | Nothing happens, because it already exists |

What happens if you need three servers instead of one? With Terraform, you change the number in the file to three. Terraform sees that one exists, and adds two.

**Remember:** you describe what you want, and Terraform works out how to get there.

**How it compares with tools you may know**

- **CloudFormation** is AWS's own tool. Terraform uses one language for AWS and for many other services.
- **Ansible** mostly sets up software on machines that already exist. Terraform mostly creates the machines.
- **OpenTofu** is an open source version that started from older Terraform code. Much of this course applies to it too, but the code here is checked with Terraform only.

**Read more:** [What is Terraform?](https://developer.hashicorp.com/terraform/intro)

## 1.5 How Terraform works

**New terms**

- **Terraform Core:** the program you installed. It reads your files, compares them with what exists, and decides what to do.
- **Provider:** a plugin that lets Terraform talk to one service, such as AWS.

Think of a translator. You speak one language, and the translator speaks to each person in theirs. Terraform Core speaks one language, and each provider translates it for one service.

```mermaid
flowchart LR
  file["Your file<br/>one server, please"] --> core["Terraform Core<br/>decides what to do"]
  core --> prov["AWS provider<br/>translates"]
  prov --> aws["AWS<br/>creates the server"]
```

Every AWS service has an **API**. That is an address where programs, instead of people, send their requests. The console uses the same kind of requests when you click a button. The provider sends them for you.

There are providers for AWS, Azure, Google Cloud, Kubernetes, GitHub and many others. Terraform downloads the ones that your files need.

**How does Terraform know what it already built?** It writes everything down in a file, called the **state**. Module 4 is all about it. For now, this is enough:

| Your file says | Terraform has already built | Terraform will |
|---|---|---|
| One server | Nothing | Create it |
| One server | One server | Do nothing |
| No server | One server | Plan to delete it |

**A first look at the code.** This is how a server looks in a Terraform file. You don't have to understand it yet, because you write your own first file in the next lecture:

```hcl
resource "aws_instance" "web" {
  instance_type = "t3.micro"
}
```

In plain words: I want one small AWS server, and I call it `web`. A real one needs one more setting, which you meet in module 3.

**Read more:** [Providers](https://developer.hashicorp.com/terraform/language/providers) · [Browse all providers](https://registry.terraform.io/browse/providers)

## 1.6 The Terraform workflow

**New terms**

- **Init:** get the folder ready and download the providers.
- **Plan:** show what would change, without changing anything.
- **Apply:** make the changes.

A builder doesn't start by knocking down a wall. First you get a quote, you read it, and then you say yes. A plan is that quote.

```mermaid
flowchart LR
  write --> init --> plan --> apply --> destroy
  apply -- change the code --> plan
```

You try the whole workflow now, with a text file on your own computer. It needs no AWS account and costs nothing.

**Step 1. Write.** From the top of the repository:

```bash
mkdir -p practice/01-workflow
cd practice/01-workflow
```

Create a file called `main.tf`:

```hcl
resource "local_file" "hello" {
  filename = "hello.txt"
  content  = "Hello from Terraform"
}
```

In plain words: I want a file to exist. It is called `hello.txt`, and it contains this sentence. `local_file` is the kind of thing, and `hello` is a name that you choose.

**Step 2. Init.** You run this once in each new folder:

```bash
terraform init
```

Terraform sees `local_file`, so it downloads the provider called `local`. Look for this line:

```text
Terraform has been successfully initialized!
```

**Step 3. Plan**

```bash
terraform plan
```

The `+` means create. The last line is the summary:

```text
Plan: 1 to add, 0 to change, 0 to destroy.
```

Nothing exists yet. A plan only shows what would happen. `(known after apply)` marks values that Terraform can't know before the file exists.

**Step 4. Apply**

```bash
terraform apply
```

Terraform shows the plan again and waits. Type the full word `yes`, and press Enter. Now look at your file:

```bash
cat hello.txt
```

```text
Hello from Terraform
```

**Step 5. Plan again.** What do you expect, now that the file exists?

```bash
terraform plan
```

```text
No changes. Your infrastructure matches the configuration.
```

This is the declarative style at work. You asked for one file, one file exists, so there is nothing to do.

**Step 6. Destroy**

```bash
terraform destroy
```

Type `yes`. `hello.txt` is gone, but `main.tf` is still there. One `terraform apply` would bring the file back.

| Command | What it does | Changes anything real? |
|---|---|---|
| `terraform init` | Prepares the folder and downloads providers | No |
| `terraform plan` | Shows what would change | No |
| `terraform apply` | Shows the plan, waits for `yes`, then does it | **Yes** |
| `terraform destroy` | Shows a plan, waits for `yes`, then deletes everything in this project | **Yes** |

Terraform also creates some files of its own in the folder:

| File | What it is |
|---|---|
| `.terraform/` | The downloaded provider |
| `.terraform.lock.hcl` | The exact provider version that was chosen. You meet it in lecture 3.2. |
| `terraform.tfstate` | The state, Terraform's record of what it built. Don't edit it or delete it. |

**If something fails**

| Message | What to do |
|---|---|
| `No configuration files` | You are in the wrong folder. Go to the one with `main.tf`. |
| `Inconsistent dependency lock file` | Run `terraform init` first |
| A line and column number | Compare that line with the example. A missing `"` or `}` is the usual cause. |

To start again, delete the `01-workflow` folder and go back to step 1.

**Read more:** [The core workflow](https://developer.hashicorp.com/terraform/intro/core-workflow) · [local_file](https://registry.terraform.io/providers/hashicorp/local/latest/docs/resources/file)

## 1.7 Recap and practice

**What you learned**

- Infrastructure as code means that your infrastructure is described in files.
- Terraform is declarative. You write the result, and it finds the steps.
- Terraform Core decides what to do. A provider talks to the service.
- The workflow is write, init, plan, apply and, at the end, destroy.

**Your turn.** Work in `practice/01-workflow`:

1. Run `terraform apply`, so that the file exists again.
2. Change the `content` in `main.tf` to a sentence of your own.
3. Run `terraform plan`, and read it before you go on.
4. Run `terraform apply`, and check the result with `cat hello.txt`.
5. Run `terraform destroy`.

<details>
<summary>What you should see in step 3</summary>

```text
-/+ resource "local_file" "hello" {
      ~ content = "Hello from Terraform" -> "Your own sentence" # forces replacement

Plan: 1 to add, 0 to change, 1 to destroy.
```

`-/+` means that Terraform deletes the old file and creates a new one, because this provider can't edit a file in place. That is why the plan counts one to add and one to destroy. Lecture 2.4 explains when this matters.

</details>

**Check yourself**

- Which command can you run as often as you like, without changing anything?
- You delete `hello.txt` by hand. What do you think the next plan says? Try it.

**Finished code:** [labs/01-workflow](../labs/01-workflow)

**Next:** in module 2 you connect Terraform to AWS and create your first real resource.

---

[Course home](../README.md) · [Command reference](command-reference.md) · [Module 2 →](02-first-resource.md)
