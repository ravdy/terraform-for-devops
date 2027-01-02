[← Module 3](03-terraform-language.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 5 →](05-dynamic-code.md)

# Module 4: State

You learn how Terraform remembers what it built, share that memory with a team, and repair it when it no longer matches.

**Finished code:** [labs/04-remote-state](../labs/04-remote-state) and [labs/04-secrets](../labs/04-secrets) · **Cost:** almost nothing, plus $0.02 an hour for the server in 4.1

**Lectures**

- [4.1 What state is for](#41-what-state-is-for)
- [4.2 Share and lock state](#42-share-and-lock-state)
- [4.3 Find a resource by its address](#43-find-a-resource-by-its-address)
- [4.4 Find and fix drift](#44-find-and-fix-drift)
- [4.5 Bring existing resources in](#45-bring-existing-resources-in)
- [4.6 Rename without destroying](#46-rename-without-destroying)
- [4.7 Let go of a resource](#47-let-go-of-a-resource)
- [4.8 Keep secrets out of state](#48-keep-secrets-out-of-state)
- [4.9 Recap and practice](#49-recap-and-practice)

## 4.1 What state is for

**New term: state file.** Terraform's record of what it built.

You wrote `aws_instance.web`. In AWS there is a server called `i-0abc123`. Nothing in AWS says that these two are the same. So how does Terraform know which server to change? It keeps a list, like a cloakroom that gives you a ticket for your coat.

**See it.** Use the server from module 3:

```bash
cd practice/03-ec2-instance      # from the top of the repository
terraform apply
less terraform.tfstate           # press q to leave
```

For each resource it holds the name in your code, the real ID in AWS, and all of its settings.

**What if you lose it?** Move the file away, and look at the plan:

```bash
mv terraform.tfstate /tmp/my-state
terraform plan                   # 4 to add, but the server is still running!
mv /tmp/my-state terraform.tfstate
terraform plan                   # No changes
```

Without its state, Terraform thinks that nothing exists, and it would build everything a second time. The first server keeps running, and you keep paying for it.

**Three rules**

1. **Never edit it by hand.** There are commands for that.
2. **Never put it in Git.** It can hold passwords as plain text.
3. **Never let two people apply to the same state at once.** They would overwrite each other's records.

Clean up with `terraform destroy`.

**Read more:** [State](https://developer.hashicorp.com/terraform/language/state) · [Purpose of state](https://developer.hashicorp.com/terraform/language/state/purpose)

## 4.2 Share and lock state

**New terms**

- **Remote backend:** a shared place that holds the state, instead of your laptop.
- **State locking:** only one person can change the state at a time.

Your state is on your laptop. A colleague wants to change the same server. If you send them the file, there are two copies, and both are soon wrong. So you keep one copy in an S3 bucket, and Terraform locks it while somebody works.

**Step 1. Create the state bucket.** A small project called `bootstrap` does this, and keeps its own state on your computer:

```bash
cd labs/04-remote-state/bootstrap     # from the top of the repository
terraform init
terraform apply
terraform output -raw state_bucket
```

The important part of [its code](../labs/04-remote-state/bootstrap/main.tf) turns on versioning, so that you can go back to an earlier copy of the state:

```hcl
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}
```

**Keep this bucket and this folder.** You use the bucket again from module 8 on.

**Step 2. Tell a project to use it**

```bash
cd ../app
cp backend.hcl.example backend.hcl
```

Open `backend.hcl` and enter your bucket's name:

```hcl
bucket = "tfcourse-state-REPLACE_ME"
region = "us-east-1"
```

The rest is in the `terraform` block in `main.tf`:

```hcl
  backend "s3" {
    key          = "labs/04-app/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
```

- `key` is the path inside the bucket. Every project needs its own.
- `use_lockfile` turns on locking. Older tutorials use a DynamoDB table for this, but you don't need one any more.

**Step 3. Connect and apply**

```bash
terraform init -backend-config=backend.hcl
terraform apply
aws s3 ls "s3://$(terraform -chdir=../bootstrap output -raw state_bucket)" --recursive
```

The list shows your state file in the bucket.

**See the lock.** Open a second terminal in the same folder. Run `terraform apply` in the first one, and don't answer the question. Then run `terraform plan` in the second one:

```text
Error: Error acquiring the state lock
```

Answer `no` in the first terminal, and the second one works again.

**If a lock was left behind** by an interrupted run, first make sure that nobody else is running Terraform. Only then:

```bash
terraform force-unlock LOCK_ID      # the ID is in the error message
```

**Moving a project that already has local state:** add the backend block, then run this once:

```bash
terraform init -backend-config=backend.hcl -migrate-state
```

**Read more:** [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3) · [State locking](https://developer.hashicorp.com/terraform/language/state/locking)

## 4.3 Find a resource by its address

**New term: resource address.** A resource's full name inside a project.

Every resource has an address, as every house has. You have used the simplest form already: the type and the name. Many commands ask for it.

Work in `labs/04-remote-state/app`:

```bash
terraform state list                      # every resource that Terraform tracks here
terraform state show aws_s3_bucket.app    # all the settings of one of them
```

| Address | Means |
|---|---|
| `aws_s3_bucket.app` | One resource |
| `data.aws_ami.al2023` | A data source |
| `aws_subnet.public["us-east-1a"]` | One copy of many. You meet these in module 5. |
| `module.vpc.aws_vpc.this` | A resource inside a module. You meet these in module 7. |

**Use it to rebuild one resource.** Sometimes the settings are right, but the thing itself is broken. Name it, and Terraform replaces only that one:

```bash
terraform plan -replace=aws_s3_bucket.app      # -/+ for this bucket
```

An address with quotes in it needs single quotes around it in the terminal:

```bash
terraform state show 'aws_subnet.public["us-east-1a"]'      # an example, for module 5
```

**Read more:** [Resource addresses](https://developer.hashicorp.com/terraform/cli/state/resource-addressing) · [state list](https://developer.hashicorp.com/terraform/cli/commands/state/list) · [state show](https://developer.hashicorp.com/terraform/cli/commands/state/show)

## 4.4 Find and fix drift

**New terms**

- **Drift:** the real infrastructure no longer matches the code.
- **Refresh:** Terraform asks AWS how things really are.

Late at night something breaks, and a colleague fixes it by hand in the console. The code doesn't know about it. What does the next plan do?

**Step 1. Cause some drift.** Work in `labs/04-remote-state/app`, and add a tag by hand:

```bash
aws s3api put-bucket-tagging --bucket "$(terraform output -raw bucket_name)" \
  --tagging 'TagSet=[{Key=Owner,Value=Bob}]'
```

`-raw` prints only the value, so that another command can use it.

**Step 2. Look at it**

```bash
terraform plan
```

Terraform refreshes first, so it sees the tag. It isn't in your code, so the plan wants to remove it.

**Step 3. Decide**

| The manual change was | Do this |
|---|---|
| A mistake | `terraform apply`, and Terraform puts things back |
| A good idea | Add it to the code, then plan until it says `No changes` |

**Look, but don't touch.** To see only what changed outside Terraform:

```bash
terraform plan -refresh-only
```

If you run `terraform apply -refresh-only`, Terraform updates its state to match reality, and leaves your infrastructure alone. The code still doesn't have the tag, so the next normal plan wants to remove it again.

**Read more:** [Plan modes](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Refresh-only mode](https://developer.hashicorp.com/terraform/tutorials/state/refresh)

## 4.5 Bring existing resources in

**New terms**

- **Import block:** tells Terraform to manage something that already exists.
- **Generated configuration:** code that Terraform writes for you from the real resource.

You join a company, and most of its AWS account was made by hand. You can't delete it all and start again. You bring it in, one piece at a time.

Work in `labs/04-remote-state/app`.

**Step 1. Make a bucket by hand,** so that you have something to import:

```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
aws s3 mb "s3://tfcourse-legacy-$ACCOUNT_ID" --region us-east-1
echo "tfcourse-legacy-$ACCOUNT_ID"
```

**Step 2. Say what you want to import.** Create `import.tf` with that name:

```hcl
import {
  to = aws_s3_bucket.legacy
  id = "tfcourse-legacy-YOUR_ACCOUNT_ID"
}
```

`to` is the address you want it to have. `id` is how AWS knows it. Every resource type uses a different kind of ID, and it is at the bottom of its documentation page.

**Step 3. Let Terraform write the first draft**

```bash
terraform plan -generate-config-out=generated.tf
```

**This can end with errors,** for example about settings that don't go together. Don't worry. Terraform writes down every setting it finds, also ones that you would never set together. The file is there anyway, and it is only a draft.

Tidy `generated.tf` until only what you need is left. Here it is the bucket's name:

```hcl
resource "aws_s3_bucket" "legacy" {
  bucket = "tfcourse-legacy-YOUR_ACCOUNT_ID"
}
```

**Step 4. Check, then apply**

```bash
terraform plan     # look for "1 to import" and "0 to destroy"
terraform apply
```

After the apply you can delete the `import` block. If the plan wants to change or replace something, your code doesn't describe the real thing yet. Change the code, not the resource.

**Read more:** [Import](https://developer.hashicorp.com/terraform/language/import) · [Generating configuration](https://developer.hashicorp.com/terraform/language/import/generating-configuration)

## 4.6 Rename without destroying

**New term: moved block.** Tells Terraform that only the name in the code changed.

A better name comes to mind, so you rename a resource in your code. To Terraform, the old one is gone and a new one appeared. Do you remember the last question in lecture 2.5?

**Step 1. See the problem.** Work in `labs/04-remote-state/app`. In `main.tf`, rename the bucket from `app` to `website`, in the resource and in the output. Then:

```bash
terraform plan      # 1 to add, 0 to change, 1 to destroy
```

**Step 2. Fix it.** Add this block:

```hcl
moved {
  from = aws_s3_bucket.app
  to   = aws_s3_bucket.website
}
```

```bash
terraform plan      # "has moved to", with 0 to add and 0 to destroy
terraform apply
```

Keep the block for a while. Your colleagues' other environments still have the old name, and the block fixes each of them at their next apply.

**You may also see** `terraform state mv OLD NEW`. It does the same, but by hand and at once, and nobody can review it in a plan. Prefer the block.

**Read more:** [moved block](https://developer.hashicorp.com/terraform/language/block/moved) · [state mv](https://developer.hashicorp.com/terraform/cli/commands/state/mv)

## 4.7 Let go of a resource

**New term: removed block.** Stop managing something, without deleting it.

Another team takes over a bucket. If you delete its code, the next apply deletes the bucket, with all their data. You want Terraform to forget it and leave it alone.

**Step 1.** Work in `labs/04-remote-state/app`. In `generated.tf`, delete the `legacy` resource block. If the `import` block is still there, delete it too.

**Step 2.** Put this in its place:

```hcl
removed {
  from = aws_s3_bucket.legacy

  lifecycle {
    destroy = false
  }
}
```

`destroy = false` is the important line. In plain words: forget it, but don't delete it.

```bash
terraform plan      # "will no longer be managed by Terraform, but will not be destroyed"
terraform apply
aws s3 ls           # the bucket is still there
```

**Clean up**

```bash
terraform destroy                          # deletes the website bucket
aws s3 rb "s3://tfcourse-legacy-$(aws sts get-caller-identity --query Account --output text)"
git checkout -- main.tf                    # puts the lab's code back
rm -f import.tf generated.tf
```

Don't destroy the state bucket in `bootstrap`. You need it later.

**Read more:** [removed block](https://developer.hashicorp.com/terraform/language/block/removed)

## 4.8 Keep secrets out of state

**New terms**

- **Sensitive value:** hidden on the screen, but still stored.
- **Ephemeral value:** used while Terraform runs, and never stored.

You mark a password as sensitive, and the plan shows `(sensitive value)`. Safe? Let's look inside the state.

This lab uses only files on your computer:

```bash
cd labs/04-secrets                 # from the top of the repository
export TF_VAR_api_token=abc123     # a made-up token. Never use a real one here.
terraform init
terraform apply
```

In [main.tf](../labs/04-secrets/main.tf), the token is a sensitive variable, and a file uses it:

```hcl
variable "api_token" {
  description = "A made-up token. Never use a real one here."
  type        = string
  sensitive   = true
}

resource "local_file" "config" {
  filename = "app.conf"
  content  = "token=${var.api_token}"
}
```

The plan hides it. Now look in the state:

```bash
grep abc123 terraform.tfstate
```

```text
            "content": "token=abc123",
```

**Hiding a value is not the same as not storing it.** Everybody who can read the state can read the token.

**Now make it ephemeral.** In `main.tf`, change `sensitive = true` to `ephemeral = true`, and plan:

```text
Error: Invalid use of ephemeral value

Ephemeral values are not valid for "content", because it is not a write-only
attribute and must be persisted to state.
```

This error is a good thing. Terraform refuses to put the value in a place that would be stored.

**A password that Terraform makes up** can be ephemeral too. The lab has one:

```hcl
ephemeral "random_password" "db" {
  length = 20
}
```

```bash
terraform state list      # only local_file.config. The password isn't there.
```

| | Hidden on screen | Kept out of state | Where you can use it |
|---|---|---|---|
| `sensitive` | Yes | **No** | Everywhere |
| `ephemeral` | Yes | Yes | Only in places that store nothing, such as provider settings and write-only arguments |

Lecture 11.3 uses a write-only argument to give a real database its password.

**In companies** you often meet [HashiCorp Vault](https://developer.hashicorp.com/vault), a separate product that stores secrets and hands them out for a short time. Terraform can read from it, and the same rule applies: read secrets as ephemeral values, so that they don't land in your state.

**Clean up:** put `sensitive = true` back, then:

```bash
terraform destroy
unset TF_VAR_api_token
```

**Read more:** [Sensitive data](https://developer.hashicorp.com/terraform/language/manage-sensitive-data) · [Ephemeral values](https://developer.hashicorp.com/terraform/language/manage-sensitive-data/ephemeral)

## 4.9 Recap and practice

**What you learned**

| Situation | Use |
|---|---|
| Several people work on one project | A remote backend with locking |
| Somebody changed something by hand | `terraform plan`, then decide |
| It exists, but isn't in the code | `import` |
| It has a new name in the code | `moved` |
| Somebody else will manage it | `removed` |
| It is a secret | An ephemeral value |

**Your turn.** Make a folder called `practice/04-state`, with a provider block for `us-east-1`:

1. Create a security group by hand:

   ```bash
   aws ec2 create-security-group --region us-east-1 --group-name tfcourse-practice \
     --description "Made by hand"
   ```

2. Import it as `aws_security_group.old`. The ID starts with `sg-`. Let Terraform write the code, and tidy it.
3. Rename it to `aws_security_group.app` in the code, without destroying it.
4. Add a tag in the AWS console. Find the drift, and undo it.
5. Run `terraform destroy`.

You are done when step 2 says `1 to import`, step 3 says `0 to add, 0 to change, 0 to destroy`, and step 4 ends with `No changes`.

<details>
<summary>Hint for step 2</summary>

Keep `name` and `description` from the generated code exactly as they are. AWS can't change either of them, so any difference forces a replacement.

</details>

**Next:** in module 5 one block of code creates many resources, and you build a network with it.

---

[← Module 3](03-terraform-language.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 5 →](05-dynamic-code.md)
