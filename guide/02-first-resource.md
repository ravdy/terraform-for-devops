[← Module 1](01-start-here.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 3 →](03-terraform-language.md)

# Module 2: Your first resource

You connect Terraform to AWS, then create, change and destroy a real S3 bucket.

**Finished code:** [labs/02-first-bucket](../labs/02-first-bucket) · **Cost:** an empty bucket costs nothing

**Lectures**

- [2.1 How Terraform signs in to AWS](#21-how-terraform-signs-in-to-aws)
- [2.2 Write your first resource](#22-write-your-first-resource)
- [2.3 Read a plan like an engineer](#23-read-a-plan-like-an-engineer)
- [2.4 Update in place or replace](#24-update-in-place-or-replace)
- [2.5 Recap and practice](#25-recap-and-practice)

## 2.1 How Terraform signs in to AWS

**New terms**

- **Provider block:** the settings for one provider, such as the AWS Region.
- **Temporary credentials:** a sign-in that expires, so there is no permanent key to leak.

In module 1, Terraform worked on your own computer. AWS first wants to know who is asking.

**Step 1. Prepare the account.** Use an AWS account that is only for learning.

> **Creating a new account? Choose "Sign up for AWS (advanced)".** AWS also offers "Sign up for AWS (new)". That one has no root user, doesn't let you create users who can open the console, and chooses the Region for you, so the steps below don't work there. If you already have such an account, activate its advanced features first, or create an advanced account for this course. See [the two ways to sign up](https://docs.aws.amazon.com/accounts/latest/reference/sign-up-for-aws.html).

1. Sign in to the console as the root user, and turn on multi-factor authentication (MFA).
2. Open **IAM**, then **Users**, and choose **Create user**.
3. Enter the name `admin`. Tick the box that gives the user access to the console, and let AWS create the password.
4. Choose **Attach policies directly**, and tick **AdministratorAccess**. It is a very broad permission, and it is reasonable only because this is a learning account.
5. Choose **Create user**, and save the sign-in address and the password. AWS shows this password only once.
6. Sign out, and sign in again as `admin`. Choose a new password if AWS asks for one, and turn on MFA for this user too.

From now on you use `admin`, and leave the root user alone.

**Step 2. Set a budget alert.** Do this before you create anything. Open **Budgets** and create a monthly cost budget with your email address. Choose an amount you would be comfortable losing, such as 20 dollars. A budget sends a warning, but it does **not** stop your resources.

**Step 3. Sign in from the terminal**

```bash
aws login
```

Enter `us-east-1` when it asks for a Region, then sign in as `admin` in the browser window. Check who you are:

```bash
aws sts get-caller-identity
```

You should see your account number, and an `Arn` that ends in `user/admin`. If it ends in `root`, run `aws logout` and sign in again as `admin`.

<details>
<summary><b>The older way: an access key. You don't need it in this course.</b></summary>

You will still see this in many companies and tutorials, so it helps to know it. An access key is a name and a password for programs.

1. In **IAM**, open your user, then **Security credentials**, and choose **Create access key**.
2. Choose **Command Line Interface (CLI)**, and confirm that you understand the advice to use something better.
3. Copy both parts. AWS shows the secret part **only once**.
4. Give them to the AWS CLI. It asks four questions. These are AWS's own example keys, and they don't work:

```bash
aws configure
```

```text
AWS Access Key ID [None]: AKIAIOSFODNN7EXAMPLE
AWS Secret Access Key [None]: wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY
Default region name [None]: us-east-1
Default output format [None]: json
```

**Why is `aws login` better?** An access key works until somebody deletes it, and it lies on your computer as plain text. Whoever finds it can use your account. `aws login` gives you temporary credentials, which end by themselves.

If you have created a key, delete it again in the same place. Never put one in your code or in Git.

</details>

**Step 4. Tell Terraform where to work.** Create the folder:

```bash
mkdir -p practice/02-first-bucket      # from the top of the repository
cd practice/02-first-bucket
```

Create `main.tf` with the provider block:

```hcl
provider "aws" {
  region = "us-east-1"
}
```

There is no password in it, and there never should be. **So where does the provider find your sign-in?** It looks in these places, in this order, and uses the first one that works:

| Order | Place | When you use it |
|---|---|---|
| 1 | The provider block | Never put keys here. Anybody who sees the code would have them. |
| 2 | Environment variables, such as `AWS_PROFILE` or `AWS_ACCESS_KEY_ID` | To switch accounts, and in pipelines |
| 3 | The AWS CLI's files in `~/.aws` | On your computer |
| 4 | The role of the container or server that Terraform runs on | On AWS itself |

**More than one account?** Give each sign-in a name, called a profile:

```bash
aws login --profile work
export AWS_PROFILE=work      # for this terminal only
unset AWS_PROFILE            # back to the default
```

**If Terraform can't find your credentials** but the `aws` command works, pass them on for the current terminal:

```bash
eval "$(aws configure export-credentials --format env)"
```

Those copies expire after a short time. Close that terminal when you are done.

**If it worked yesterday but not today,** your session has ended. It lasts 12 hours at most, so run `aws login` again.

**Before a long apply,** such as the cluster in module 9, run `aws login` again as well. Terraform can't always renew a sign-in that ends in the middle of its work. If that happens, sign in and run the same command again. Terraform carries on from its state.

**Read more:** [aws login](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sign-in.html) · [AWS provider authentication](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 2.2 Write your first resource

**New terms**

- **Resource:** one thing that you want to exist, such as a bucket.
- **Argument:** a setting that you write.
- **Attribute:** a value that you can read from the resource later, such as its ID.

Think of an order form. The type says what you are ordering, and the arguments are the fields you fill in. The attributes are what comes back on the receipt.

Add this to `main.tf`, below the provider block:

```hcl
# Terraform adds a unique suffix, because bucket names are global.
resource "aws_s3_bucket" "first" {
  bucket_prefix = "my-first-terraform-"

  tags = {
    Name = "My first Terraform bucket"
  }
}
```

| Part | Meaning |
|---|---|
| `resource` | I want this to exist |
| `"aws_s3_bucket"` | The type. The part before the first `_` is the provider. |
| `"first"` | A name you choose. It is used only inside your code, and AWS never sees it. |
| `bucket_prefix` | An argument. Bucket names must be unique across all AWS customers, so Terraform adds a unique ending. |
| `tags` | Labels that help you find things and see what they cost |

The type and the name together identify the resource, so you can't use the same pair twice.

You are not expected to remember the arguments. Open the [aws_s3_bucket page](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket), as everybody does. It lists the arguments first, and the attributes below them.

**Check it.** Get the folder ready, then look for mistakes without contacting AWS:

```bash
terraform init
terraform validate
```

```text
Success! The configuration is valid.
```

**Read more:** [resource block](https://developer.hashicorp.com/terraform/language/block/resource) · [aws_s3_bucket](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket)

## 2.3 Read a plan like an engineer

**New terms**

- **Plan symbols:** the signs in front of each line, which show what will happen to it.
- **Known after apply:** a value that AWS decides, so Terraform can't show it yet.

Imagine that a colleague sends you a plan with 300 lines and asks: is this safe? You don't read it from top to bottom. You read it in this order:

1. **The last line.** How many are added, changed and destroyed?
2. **The lines that start with `#`.** Which resources are they?
3. **The symbols.** Is anything destroyed or replaced that you didn't expect?
4. **Only then the details.**

```bash
terraform plan
```

Shortened, it looks like this:

```text
  # aws_s3_bucket.first will be created
  + resource "aws_s3_bucket" "first" {
      + arn           = (known after apply)
      + bucket        = (known after apply)
      + bucket_prefix = "my-first-terraform-"
      + tags          = {
          + "Name" = "My first Terraform bucket"
        }
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

| Symbol | Meaning |
|---|---|
| `+` | Create |
| `~` | Change |
| `-` | Destroy |
| `-/+` | Replace: destroy, then create |

`bucket_prefix` is your value. `arn` and the full `bucket` name say `(known after apply)`, because they exist only once AWS has created the bucket.

**Now create it**

```bash
terraform apply
```

Read the plan, type `yes`, and check:

```bash
aws s3 ls
terraform plan      # No changes
```

**Read more:** [plan](https://developer.hashicorp.com/terraform/cli/commands/plan) · [apply](https://developer.hashicorp.com/terraform/cli/commands/apply)

## 2.4 Update in place or replace

**New terms**

- **In-place update:** AWS changes a setting, and the resource stays.
- **Replacement:** the resource is deleted, and a new one is built.

You can repaint a house while you live in it. To move it to another street, you have to build a new one. Some changes in AWS are paint, and others are a new house.

**A small change.** Add a tag:

```hcl
  tags = {
    Name  = "My first Terraform bucket"
    Owner = "Platform team"
  }
```

```bash
terraform plan      # ~ and "0 to add, 1 to change, 0 to destroy"
terraform apply
```

**A big change.** Edit the prefix, and run only a plan:

```hcl
  bucket_prefix = "my-second-terraform-"
```

```bash
terraform plan      # -/+ and "1 to add, 0 to change, 1 to destroy"
```

AWS can't rename a bucket, so Terraform would delete it and create another. The plan marks the line that causes it:

```text
      ~ bucket_prefix = "my-first-terraform-" -> "my-second-terraform-" # forces replacement
```

For an empty bucket that is fine. For a database full of customers it would be a disaster. **Whenever you see `forces replacement`, stop and think.**

This is also what you saw in lecture 1.7, when a new sentence replaced the whole text file.

Undo the prefix, then clean up:

```bash
terraform destroy
```

The bucket is gone, but you still have the code. `terraform apply` can bring it back at any time.

**Read more:** [How Terraform changes resources](https://developer.hashicorp.com/terraform/language/resources) · [destroy](https://developer.hashicorp.com/terraform/cli/commands/destroy)

## 2.5 Recap and practice

**What you learned**

- The provider finds your sign-in by itself. Keys never go in the code.
- A resource has a type, a name and arguments. AWS gives attributes back.
- Read the last line of a plan first, then look for `-` and `-/+`.
- Some changes update a resource, and others replace it.

**Your turn.** Work in `practice/02-first-bucket`:

1. Add a second bucket called `second`, with a prefix and a `Name` tag of its own. Apply.
2. Before you run anything, predict what each of these changes does to it: update or replace?
   - a new value for the `Name` tag
   - a new `bucket_prefix`
   - `force_destroy = true`
   - a new resource name in the code, such as `backup` instead of `second`
3. Make one change at a time, and check it with `terraform plan`. Don't apply.
4. Run `terraform destroy`.

<details>
<summary>Compare your answers</summary>

| Change | Result |
|---|---|
| `Name` tag | Update in place |
| `bucket_prefix` | Replace |
| `force_destroy = true` | Update in place. It only changes how Terraform deletes the bucket. |
| The name in the code | One bucket destroyed and one created, because Terraform thinks they are two different things. Lecture 4.6 shows how to avoid that. |

</details>

**Finished code:** [labs/02-first-bucket](../labs/02-first-bucket)

**Next:** in module 3 you learn the language itself, and launch a web server with it.

---

[← Module 1](01-start-here.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 3 →](03-terraform-language.md)
