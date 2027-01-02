[← Module 7](07-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 9 →](09-larger-modules.md)

# Module 8: Environments and quality

You run development and production from the same code, and catch mistakes before they reach AWS.

**Code:** [capstone/infra](../capstone/infra) and [capstone/modules](../capstone/modules) · **Cost:** nothing. You only run plans and tests here.

**Lectures**

- [8.1 Dev and prod from the same code](#81-dev-and-prod-from-the-same-code)
- [8.2 When to use workspaces](#82-when-to-use-workspaces)
- [8.3 Stop bad changes early](#83-stop-bad-changes-early)
- [8.4 Watch without blocking](#84-watch-without-blocking)
- [8.5 Find mistakes without running](#85-find-mistakes-without-running)
- [8.6 Test your modules](#86-test-your-modules)
- [8.7 Test without AWS](#87-test-without-aws)
- [8.8 Debug like a professional](#88-debug-like-a-professional)
- [8.9 Recap and practice](#89-recap-and-practice)

## 8.1 Dev and prod from the same code

**New term: partial backend configuration.** Leaving a part of the backend open, and filling it in when you run `init`.

You need a small environment for testing, and a big one for customers. If they were two copies of the code, they would soon be different, and your tests would prove nothing. So there is one code base. Only the values differ, and each environment has a state of its own.

The project is [capstone/infra](../capstone/infra), the first layer of the online store. Only the files in its [envs](../capstone/infra/envs) folder differ:

| | Dev | Prod |
|---|---|---|
| Zones | 2 | 3 |
| NAT gateways | 1, shared | 1 in each zone |
| Web servers | 2 to 4 | 3 to 9 |
| Database standby copy | No | Yes |
| Address range | `10.0.0.0/16` | `10.1.0.0/16` |
| State file | `dev/infra.tfstate` | `prod/infra.tfstate` |

The values come from `dev.tfvars` or `prod.tfvars`. But a backend can't use variables, because Terraform reads it before anything else. So the code leaves it incomplete:

```hcl
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
```

The missing part is in `dev.backend.hcl` or `prod.backend.hcl`:

```hcl
bucket = "tfcourse-state-REPLACE_ME"
region = "us-east-1"
key    = "dev/infra.tfstate"
```

**Step 1. Enter your state bucket.** Use the bucket from module 4. Run this from the top of the repository, and it fills in every file that needs the name:

```bash
BUCKET=$(terraform -chdir=labs/04-remote-state/bootstrap output -raw state_bucket)
echo "$BUCKET"
grep -rl 'tfcourse-state-REPLACE_ME' capstone | while read -r f; do
  sed -i.bak "s/tfcourse-state-REPLACE_ME/$BUCKET/" "$f" && rm "$f.bak"
done
```

**Step 2. Plan for dev**

```bash
cd capstone/infra
terraform init -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars
```

**Don't apply yet.** This project also creates a Kubernetes cluster, a database and a queue, which come in modules 9 and 11.

**Step 3. Switch to prod**

```bash
terraform init -reconfigure -backend-config=envs/prod.backend.hcl
terraform plan -var-file=envs/prod.tfvars
```

`-reconfigure` changes to the other state without copying anything between them. Compare the last lines of the two plans.

> Always use the backend file and the variable file of the **same** environment. If you mix them, the plan tries to rebuild one environment as the other. Switch back to dev before you go on:
>
> ```bash
> terraform init -reconfigure -backend-config=envs/dev.backend.hcl
> ```

**Read more:** [Backend configuration](https://developer.hashicorp.com/terraform/language/backend) · [Variable files](https://developer.hashicorp.com/terraform/language/values/variables)

## 8.2 When to use workspaces

**New term: workspace.** A second state for the same folder and the same backend.

You want to try something, without touching dev. For that you need the same code with an empty state, for an hour. A workspace gives you exactly that.

Try it with a small project that costs nothing. Use `labs/02-first-bucket`:

```bash
cd labs/02-first-bucket         # from the top of the repository
terraform init
terraform apply                 # in the workspace called default
terraform workspace new test
terraform plan                  # 1 to add: this state is empty
terraform apply                 # a second bucket
terraform workspace list        # the star shows where you are
```

Now there are two buckets from one folder. Your code can ask where it is, with `terraform.workspace`:

```hcl
    Name = "Bucket for ${terraform.workspace}"
```

**Clean up,** the short-lived copy first:

```bash
terraform destroy
terraform workspace select default
terraform workspace delete test
terraform destroy
```

**Why don't we use them for prod?**

| | Workspaces | Separate backend files |
|---|---|---|
| Good for | Short-lived copies | Dev and prod |
| Which one am I in? | You can't see it in the code or the folder | You name it in every command |
| Different accounts or permissions for prod | Difficult, because all share one backend | Easy |

One forgotten `workspace select`, and you destroy the wrong environment. That is fine for a test copy, and not for production.

**Read more:** [Workspaces](https://developer.hashicorp.com/terraform/language/state/workspaces) · [workspace command](https://developer.hashicorp.com/terraform/cli/commands/workspace)

## 8.3 Stop bad changes early

**New terms**

- **Precondition:** must be true before Terraform works on a resource.
- **Postcondition:** must be true for the result.

In lecture 3.8 you checked one input. But some mistakes appear only when things come together. Three zones and at most two servers? Each value is fine. Together they leave one zone empty.

A pilot does the same: a checklist before the start, and a look at the instruments after it.

**Precondition,** from the Auto Scaling group in the [web module](../capstone/modules/web/main.tf):

```hcl
    precondition {
      condition     = var.capacity.max >= length(var.private_subnet_ids)
      error_message = "capacity.max must allow at least one server in each zone."
    }
```

**Postcondition,** from the data source that finds the server image. `self` means this object:

```hcl
  lifecycle {
    postcondition {
      condition     = self.architecture == "x86_64"
      error_message = "The image must be x86_64 to match the instance type."
    }
  }
```

Both go inside a `lifecycle` block.

**Break it.** In `capstone/infra`, plan with room for a single server:

```bash
cd capstone/infra       # from the top of the repository
terraform plan -var-file=envs/dev.tfvars -var='web_capacity={min=1,desired=1,max=1}'
```

```text
Error: Resource precondition failed

capacity.max must allow at least one server in each zone.
```

| Check | Looks at | When |
|---|---|---|
| `validation` | One input | First |
| `precondition` | Several values together | Before Terraform works on the resource |
| `postcondition` | The result | After it was read or created |

All three stop the run.

**Read more:** [Validate your configuration](https://developer.hashicorp.com/terraform/language/validate)

## 8.4 Watch without blocking

**New term: check block.** A test that warns you, but never stops the run.

The apply was green. But does the website work? Terraform knows only that AWS accepted the settings. A smoke detector doesn't lock the door. It makes a noise, and you decide.

From [capstone/infra/main.tf](../capstone/infra/main.tf):

```hcl
check "web_tier_responds" {
  data "http" "web" {
    url = local.web_url
  }

  assert {
    condition     = data.http.web.status_code == 200
    error_message = "The web tier returned ${data.http.web.status_code}. New instances can need a few minutes."
  }
}
```

It opens the page, and expects the answer 200. The data source inside the block belongs to the check, so if the page can't be reached, that is a warning too and not an error.

**Try it** with something that is running already. Create `practice/08-check/main.tf`:

```hcl
check "docs_respond" {
  data "http" "docs" {
    url    = "https://developer.hashicorp.com/terraform"
    method = "HEAD" # ask for the status only, not for the whole page
  }

  assert {
    condition     = data.http.docs.status_code == 404
    error_message = "The page returned ${data.http.docs.status_code}."
  }
}
```

The condition is wrong on purpose.

```bash
terraform init
terraform apply
```

```text
Warning: Check block assertion failed

The page returned 200.

Apply complete! Resources: 0 added, 0 changed, 0 destroyed.
```

You get a warning, and the apply still completes. Above it, Terraform also lists the data source with everything it read. Correct the condition to `200`, and it is quiet.

**When you deploy the store in module 9,** you will probably see this warning once, because the servers are still starting. Plan again a few minutes later, and it is gone.

**Read more:** [check block](https://developer.hashicorp.com/terraform/language/block/check)

## 8.5 Find mistakes without running

**New terms**

- **Static check:** reads the code, and runs nothing.
- **Linter:** a static check that also knows good habits and common mistakes.

A spelling checker finds mistakes in a letter before you send it. These three do the same for your code. Run them before every commit, from the top of the repository:

```bash
terraform fmt -recursive     # fixes the layout in every folder
```

```bash
cd labs/03-ec2-instance
terraform init
terraform validate           # finds wrong names and types
```

`validate` knows that an instance type is text. It doesn't know that `t9.gigantic` isn't a real one. **TFLint** does. Install it from its [install instructions](https://github.com/terraform-linters/tflint#installation). This repository has the AWS rules in [.tflint.hcl](../.tflint.hcl):

```hcl
plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
```

From the top of the repository:

```bash
tflint --init
tflint --recursive --config="$(pwd)/.tflint.hcl"
```

**Try it.** In your server from module 3, write `instance_type = "t9.gigantic"`, and run both `terraform validate` and `tflint`. Only one of them complains.

| Tool | Finds |
|---|---|
| `fmt` | Untidy layout |
| `validate` | Wrong names, wrong types, missing arguments |
| `tflint` | Values that AWS doesn't have, and unused code |

For teams, also look at a security scanner, such as [Trivy](https://trivy.dev) or [Checkov](https://www.checkov.io). They warn you about risky settings.

**Read more:** [fmt](https://developer.hashicorp.com/terraform/cli/commands/fmt) · [validate](https://developer.hashicorp.com/terraform/cli/commands/validate) · [TFLint AWS rules](https://github.com/terraform-linters/tflint-ruleset-aws)

## 8.6 Test your modules

**New terms**

- **Test file:** a file that ends in `.tftest.hcl`, in the folder `tests`.
- **Run block:** one test. It runs a plan or an apply of your module.
- **Assertion:** what must be true afterwards.

Other people use your VPC module. You improve it, and everything looks fine. Did you break something for them? You could check it by hand after every change. Or you write the check down once, and let Terraform do it.

Open [vpc.tftest.hcl](../capstone/modules/vpc/tests/vpc.tftest.hcl). Each test sets some inputs, runs a plan, and looks at the result:

```hcl
run "prod_uses_one_nat_gateway_per_zone" {
  command = plan

  variables {
    az_count           = 3
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "Prod should have one NAT gateway in each zone."
  }
}
```

Read it aloud: with three zones and no shared gateway, there must be three NAT gateways.

**A test can also expect a failure:**

```hcl
run "rejects_a_single_zone" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
```

**Run them**

```bash
cd capstone/modules/vpc      # from the top of the repository
terraform init
terraform test               # 5 passed, 0 failed
```

**What to test?** The decisions in your module: conditions, calculations and validation rules. Don't test that AWS can create a VPC.

With `command = apply`, which is also the default, a test creates the real thing, checks it and destroys it again. That is the most honest test, but it takes time and costs money.

**Read more:** [Tests](https://developer.hashicorp.com/terraform/language/tests) · [test command](https://developer.hashicorp.com/terraform/cli/commands/test)

## 8.7 Test without AWS

**New term: mock provider.** A pretend provider that makes up its answers.

The tests in the last lecture ran in seconds, and you didn't sign in. How? A flight simulator has no real plane either. Look at the top of the same file:

```hcl
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
}
```

`mock_provider` replaces the AWS provider. It creates nothing, and needs no account. Where the module needs a realistic answer, such as the names of the zones, you give it one.

For the [S3 bucket module](../capstone/modules/s3-bucket/tests/s3_bucket.tftest.hcl), one line is enough:

```hcl
mock_provider "aws" {}

run "blocks_public_access" {
  command = plan

  variables {
    name_prefix = "tfcourse-test-"
  }

  assert {
    condition     = aws_s3_bucket_public_access_block.this.restrict_public_buckets
    error_message = "Every bucket must block public access."
  }
}
```

```bash
cd capstone/modules/s3-bucket      # from the top of the repository
terraform init
terraform test                     # 2 passed, 0 failed
```

| | Mock provider | Real provider |
|---|---|---|
| Speed and cost | Seconds, and free | Minutes, and costs money |
| Finds mistakes in your logic | Yes | Yes |
| Finds out that AWS refuses a setting | **No** | Yes |

Use mocks for every change, and a real plan before every release.

**Read more:** [Mocks](https://developer.hashicorp.com/terraform/language/tests/mocking)

## 8.8 Debug like a professional

**New term: debug log.** Everything that Terraform and its providers do, line by line.

**First, read the error.** It names the file, the line and the resource. The real reason is usually in the last sentence, which comes from AWS.

| Error | What it means | What to do |
|---|---|---|
| `No valid credential sources found` | Your sign-in has expired | `aws login`. If it still fails, see [lecture 2.1](02-first-resource.md#21-how-terraform-signs-in-to-aws). |
| `Error acquiring the state lock` | Somebody else is running Terraform, or a run was interrupted | Ask first. Then `terraform force-unlock LOCK_ID` |
| `already exists` | It is in AWS but not in your state | Import it, or choose another name |
| `Invalid for_each argument` | The keys depend on something AWS hasn't created yet | Use keys you know in advance, such as names you wrote, not IDs |
| `Cycle` | Two resources each need the other one first | See [lecture 6.1](06-control-changes.md#61-break-a-dependency-cycle) |
| `Module not installed` | You added a module or changed its source | `terraform init` |
| `Backend configuration changed` | The backend differs from the last init | `-reconfigure` to switch, or `-migrate-state` to copy the state across |
| `Unsupported Terraform Core version` | Your Terraform doesn't match `required_version` | Install the version that the project asks for |
| `AccessDenied` or `UnauthorizedOperation` | Your user isn't allowed to do this | Check who you are with `aws sts get-caller-identity` |
| `VcpuLimitExceeded`, or a limit was exceeded | Your account's quota is too low | Ask for more in the Service Quotas console, or use smaller servers |

**If an apply fails halfway,** don't delete anything by hand. Terraform saved what it finished. Fix the problem and apply again, and it carries on from there.

**When the message isn't enough, turn on the log.** Use any project from this course:

```bash
TF_LOG=DEBUG terraform plan 2> debug.log
grep -i "error" debug.log | head
```

In PowerShell:

```powershell
$env:TF_LOG = "DEBUG"
terraform plan 2> debug.log
Remove-Item Env:TF_LOG
```

You see every request to AWS, and every answer. That often shows a permission or a value that the short message left out.

**To see only the provider's side,** use `TF_LOG_PROVIDER=DEBUG` instead.

> The log can contain secrets. Check it before you share it, and delete it afterwards.

**Try it.** Set `AWS_PROFILE` to a name that doesn't exist, run a plan, and find the reason in the error. Then unset it.

**Read more:** [Debugging](https://developer.hashicorp.com/terraform/internals/debugging)

## 8.9 Recap and practice

**What you learned**

| Tool | Finds a mistake | Needs AWS? |
|---|---|---|
| `fmt`, `validate`, `tflint` | While you write | No |
| `terraform test` with a mock | Before you commit | No |
| `validation`, `precondition`, `postcondition` | During the plan or apply, and stops | Yes |
| `check` | At the end, and only warns | Yes |

**Your turn.** Break the VPC module on purpose, and write a test that catches it. You need no AWS account:

1. Go to `capstone/modules/vpc`, and run `terraform test`. All tests pass.
2. In `main.tf`, find the public route table association, and change its `for_each` to `{ for az, s in aws_subnet.public : az => s if az != "us-east-1b" }`. One public subnet now has no route to the internet.
3. Run the tests again. They still pass! Nobody thought of this mistake.
4. Write a new `run` block that catches it. What must be true for every public subnet?
5. Undo the mistake with `git checkout -- main.tf`. Your new test should pass now.

<details>
<summary>One possible test</summary>

```hcl
run "every_public_subnet_has_a_route_table" {
  command = plan

  assert {
    condition     = length(aws_route_table_association.public) == length(aws_subnet.public)
    error_message = "Every public subnet needs a route table."
  }
}
```

</details>

**Next:** in module 9 you use everything so far for the biggest module of the course, a Kubernetes cluster.

---

[← Module 7](07-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 9 →](09-larger-modules.md)
