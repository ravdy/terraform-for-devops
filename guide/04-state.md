[← Module 3](03-terraform-language.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 5 →](05-vpc.md)

# Module 4: State

You move your state to S3 and learn to handle drift, imports and renames.

**Finished code:** [labs/04-remote-state](../labs/04-remote-state) · **Cost:** almost nothing

**Lectures**

- [4.1 What state is for](#41-what-state-is-for)
- [4.2 Share state in S3](#42-share-state-in-s3)
- [4.3 Look inside state](#43-look-inside-state)
- [4.4 Drift](#44-drift)
- [4.5 Import, move and remove](#45-import-move-and-remove)

## 4.1 What state is for

**New idea: state file.** Terraform's record of what it built.

After an apply, `terraform.tfstate` holds three things for each resource: the name in your code, the real ID in AWS, and all of its settings. Nothing in AWS says that server `i-0abc...` is the one you called `web`. The state is what connects them.

If you lose the state, your servers keep running, but Terraform has forgotten them. The next apply would try to create everything again.

**Three rules**

1. **Never edit it by hand.** There are commands for that.
2. **Never put it in Git.** It can hold passwords as plain text.
3. **Never let two people apply to the same state at once.** They would overwrite each other's records.

**Read more:** [State](https://developer.hashicorp.com/terraform/language/state) · [Purpose of state](https://developer.hashicorp.com/terraform/language/state/purpose)

## 4.2 Share state in S3

**New idea: remote backend.** Shared, locked storage for state.

**Step 1. Create the state bucket.** A small project called `bootstrap` does this, and keeps its own state on your computer.

```bash
cd labs/04-remote-state/bootstrap     # from the top of the repository
terraform init
terraform apply
terraform output -raw state_bucket
```

The important part of [its code](../labs/04-remote-state/bootstrap/main.tf):

```hcl
resource "aws_s3_bucket" "state" {
  bucket_prefix = "tfcourse-state-"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}
```

Versioning lets you go back to an earlier copy of the state. `prevent_destroy` makes Terraform refuse any plan that would delete the bucket.

**Keep this bucket and this folder.** You use the bucket again in modules 8 to 13.

**Step 2. Tell the app project to use it**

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
- `use_lockfile` lets only one person apply at a time. Older tutorials use a DynamoDB table for this, but you don't need one any more.

**Step 3. Connect and apply**

```bash
terraform init -backend-config=backend.hcl
terraform apply
aws s3 ls "s3://$(terraform -chdir=../bootstrap output -raw state_bucket)" --recursive
```

The list shows your state file in the bucket.

**Moving a project that already has local state:** add the backend block, then run this once.

```bash
terraform init -backend-config=backend.hcl -migrate-state
```

**Read more:** [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3) · [Backend configuration](https://developer.hashicorp.com/terraform/language/backend) · [State locking](https://developer.hashicorp.com/terraform/language/state/locking)

## 4.3 Look inside state

**New idea: resource address.** A resource's full name inside a project.

Work in `labs/04-remote-state/app`.

```bash
terraform state list                      # every resource that Terraform tracks here
terraform state show aws_s3_bucket.app    # all the settings of one of them
```

**Rename a resource in the state**

If you rename `app` to `website` in the code only, the plan wants to destroy one bucket and create another. This command tells Terraform that it is the same bucket:

```bash
terraform state mv aws_s3_bucket.app aws_s3_bucket.website
terraform state list
```

It changes the state only, not your code. Lecture 4.5 shows a better way, so put the old name back:

```bash
terraform state mv aws_s3_bucket.website aws_s3_bucket.app
terraform plan     # should say: No changes
```

**A lock that was left behind**

If an apply was interrupted, you may see `Error acquiring the state lock` with a lock ID. First make sure that nobody else is running Terraform. Only then:

```bash
terraform force-unlock LOCK_ID
```

**Read more:** [state list](https://developer.hashicorp.com/terraform/cli/commands/state/list) · [state show](https://developer.hashicorp.com/terraform/cli/commands/state/show) · [state mv](https://developer.hashicorp.com/terraform/cli/commands/state/mv) · [Resource addresses](https://developer.hashicorp.com/terraform/cli/state/resource-addressing)

## 4.4 Drift

**New idea: drift.** Real infrastructure no longer matches the code.

**Cause some drift.** Add the tag `Owner = Bob` to the bucket in the console, or use this command:

```bash
aws s3api put-bucket-tagging --bucket "$(terraform output -raw bucket_name)" \
  --tagging 'TagSet=[{Key=Owner,Value=Bob}]'
terraform plan
```

The plan wants to remove the tag, because it isn't in your code. You decide:

| The manual change was | Do this |
|---|---|
| A mistake | `terraform apply`, and Terraform puts things back |
| A good idea | Add it to the code, then plan until it says `No changes` |

**Look at drift only**

```bash
terraform plan -refresh-only
```

If you apply in this mode, Terraform updates the state to match reality and leaves your infrastructure alone.

**Rebuild one broken resource.** The settings are right, but the thing itself is broken. This example is for the server in module 3:

```bash
terraform apply -replace=aws_instance.web
```

**Read more:** [plan modes](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Forcing replacement](https://developer.hashicorp.com/terraform/cli/state/taint)

## 4.5 Import, move and remove

**New idea: import.** Bringing an existing resource under Terraform.

| Block | Use it to |
|---|---|
| `import` | Start managing something that already exists |
| `moved` | Rename something without rebuilding it |
| `removed` | Stop managing something without deleting it |

All three appear in the plan, so you can check before anything happens. Work in `labs/04-remote-state/app`.

**Import.** Create a bucket by hand, so that you have something to import:

```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
aws s3 mb "s3://tfcourse-legacy-$ACCOUNT_ID" --region us-east-1
echo "tfcourse-legacy-$ACCOUNT_ID"
```

Create `import.tf` with that name:

```hcl
import {
  to = aws_s3_bucket.legacy
  id = "tfcourse-legacy-YOUR_ACCOUNT_ID"
}
```

Let Terraform write the first draft of the resource block:

```bash
terraform plan -generate-config-out=generated.tf
```

Tidy `generated.tf`. Usually the bucket's name is all you need:

```hcl
resource "aws_s3_bucket" "legacy" {
  bucket = "tfcourse-legacy-YOUR_ACCOUNT_ID"
}
```

```bash
terraform plan     # look for "1 to import" and "0 to destroy"
terraform apply
```

After the apply you can delete the `import` block.

**Moved.** In `main.tf`, rename the resource from `app` to `website`. Rename it in the output too. Then add:

```hcl
moved {
  from = aws_s3_bucket.app
  to   = aws_s3_bucket.website
}
```

```bash
terraform plan     # "has moved to", with 0 to add and 0 to destroy
terraform apply
```

**Removed.** Note the bucket's name first, because Terraform is about to forget it:

```bash
terraform output -raw bucket_name
```

Then delete the `website` resource block, its output, and the `moved` block, and add this:

```hcl
removed {
  from = aws_s3_bucket.website

  lifecycle {
    destroy = false
  }
}
```

```bash
terraform apply
```

Terraform forgets the bucket, and the bucket stays in AWS.

**Clean up**

```bash
terraform destroy                          # deletes the imported bucket
aws s3 rb s3://NAME_OF_THE_REMOVED_BUCKET  # Terraform no longer manages this one
git checkout -- main.tf                    # puts the lab's code back
rm -f import.tf generated.tf
```

Don't destroy the state bucket in `bootstrap`. You need it later.

**Read more:** [Import](https://developer.hashicorp.com/terraform/language/import) · [moved block](https://developer.hashicorp.com/terraform/language/block/moved) · [removed block](https://developer.hashicorp.com/terraform/language/block/removed)

---

[← Module 3](03-terraform-language.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 5 →](05-vpc.md)
