[← Module 7](07-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 9 →](09-eks.md)

# Module 8: Environments and quality

You run dev and prod from the same code, and catch mistakes before they reach AWS.

**Code:** [capstone/infra](../capstone/infra) and [capstone/modules](../capstone/modules) · **Cost:** nothing. You only run plans and tests here.

**Lectures**

- [8.1 Dev and prod from the same code](#81-dev-and-prod-from-the-same-code)
- [8.2 Catch mistakes early](#82-catch-mistakes-early)
- [8.3 Format, validate and lint](#83-format-validate-and-lint)
- [8.4 Test your modules](#84-test-your-modules)
- [8.5 When things go wrong](#85-when-things-go-wrong)

## 8.1 Dev and prod from the same code

**New idea: environment isolation.** A separate state for each environment.

Both environments use the same code. Only the files in [capstone/infra/envs](../capstone/infra/envs) differ:

| | Dev | Prod |
|---|---|---|
| Zones | 2 | 3 |
| NAT gateways | 1, shared | 1 in each zone |
| Back office servers | 2 to 4 | 3 to 9 |
| Database standby copy | No | Yes |
| Address range | `10.0.0.0/16` | `10.1.0.0/16` |
| State file | `dev/infra.tfstate` | `prod/infra.tfstate` |

**Enter your state bucket.** Use the bucket from module 4. Run this from the top of the repository, and it fills in every file that needs the name:

```bash
BUCKET=$(terraform -chdir=labs/04-remote-state/bootstrap output -raw state_bucket)
echo "$BUCKET"
grep -rl 'tfcourse-state-REPLACE_ME' capstone | while read -r f; do
  sed -i.bak "s/tfcourse-state-REPLACE_ME/$BUCKET/" "$f" && rm "$f.bak"
done
```

**Plan for dev**

```bash
cd capstone/infra
terraform init -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars
```

**Don't apply yet.** This project also creates the Kubernetes cluster, the database and the order queue, which come in modules 9 and 11.

**Switch to prod**

```bash
terraform init -reconfigure -backend-config=envs/prod.backend.hcl
terraform plan -var-file=envs/prod.tfvars
```

`-reconfigure` changes to the other state without copying anything between them.

> Always use the backend file and the variable file of the **same** environment. If you mix them, the plan tries to rebuild one environment as the other. Switch back to dev before you go on:
>
> ```bash
> terraform init -reconfigure -backend-config=envs/dev.backend.hcl
> ```

**Workspaces** give you a second state from the same folder. They are handy for a short experiment, but not for separating production, because nothing in the code shows which one you are in:

```bash
terraform workspace new test
terraform workspace list
terraform workspace select default
terraform workspace delete test
```

**Read more:** [Partial backend configuration](https://developer.hashicorp.com/terraform/language/backend) · [Workspaces](https://developer.hashicorp.com/terraform/language/state/workspaces)

## 8.2 Catch mistakes early

**New idea: check block.** A health test that warns but never blocks.

| Tool | When it runs | If it fails | Use it when |
|---|---|---|---|
| `validation` | First, on one variable | Stops | The input is wrong |
| `precondition` | Before Terraform works on a resource | Stops | The combination is impossible |
| `postcondition` | After, on the result | Stops | You got something unexpected |
| `check` | At the end, on the whole system | Warns only | You want to know if the system is healthy |

**Precondition,** from the [web module](../capstone/modules/web/main.tf):

```hcl
  lifecycle {
    precondition {
      condition     = length(var.public_subnet_ids) >= 2
      error_message = "An Application Load Balancer needs subnets in at least two zones."
    }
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

**Check,** from [capstone/infra/main.tf](../capstone/infra/main.tf):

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

You will probably see this warning on the first apply, because the servers are still starting. Run a plan a few minutes later, and it is gone.

**Read more:** [Validate your configuration](https://developer.hashicorp.com/terraform/language/validate) · [check block](https://developer.hashicorp.com/terraform/language/block/check)

## 8.3 Format, validate and lint

**New idea: linting.** Scanning code for likely mistakes.

Run these before every commit:

```bash
terraform fmt -recursive     # fixes the layout in every folder
terraform validate           # finds wrong names and types. Run init first.
```

`validate` knows that an instance type is text. It doesn't know that `t9.gigantic` isn't a real one. **TFLint** does. Install it from its [install instructions](https://github.com/terraform-linters/tflint#installation), then turn on the AWS rules. This repository has them in [.tflint.hcl](../.tflint.hcl):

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

`--config` makes TFLint use these rules in every folder.

For teams, also look at a security scanner, such as [Trivy](https://trivy.dev) or [Checkov](https://www.checkov.io). They warn you about risky settings.

**Read more:** [fmt](https://developer.hashicorp.com/terraform/cli/commands/fmt) · [validate](https://developer.hashicorp.com/terraform/cli/commands/validate) · [TFLint AWS rules](https://github.com/terraform-linters/tflint-ruleset-aws)

## 8.4 Test your modules

**New idea: mock provider.** A pretend AWS for free, fast tests.

Tests are in a `tests` folder, in files that end in `.tftest.hcl`. This is part of [vpc.tftest.hcl](../capstone/modules/vpc/tests/vpc.tftest.hcl).

**The mock.** It creates nothing and needs no account:

```hcl
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
}
```

**A test.** It sets variables, runs a plan and checks the result:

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

**A test that expects a failure:**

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
terraform test               # 4 passed, 0 failed
```

**Now break the module.** In `main.tf`, change the `nat_azs` line to `nat_azs = [local.azs[0]]` and run the tests again. The production test fails, which is the mistake we wanted to catch. Undo it with `git checkout -- main.tf`.

**Read more:** [Tests](https://developer.hashicorp.com/terraform/language/tests) · [Mocks](https://developer.hashicorp.com/terraform/language/tests/mocking) · [test command](https://developer.hashicorp.com/terraform/cli/commands/test)

## 8.5 When things go wrong

**New idea: debug logging.** Seeing every call that Terraform makes.

Read the error from the top. It names the file, the line and the resource. The real reason is usually in the last sentence, which comes from AWS.

| Error | What it means | What to do |
|---|---|---|
| `No valid credential sources found` | Your sign-in has expired | `aws login`. If it still fails, see [lecture 2.2](02-first-resource.md#22-prepare-your-aws-account). |
| `Error acquiring the state lock` | Somebody else is running Terraform, or a run was interrupted | Ask first. Then `terraform force-unlock LOCK_ID` |
| `already exists` | It is in AWS but not in your state | Import it, or choose another name |
| `Invalid for_each argument` | The keys depend on something AWS hasn't created yet | Use keys you know in advance, such as names you wrote, not IDs |
| `Cycle` | Two resources each need the other one first | Split one of them, for example into separate security group rules |
| `Module not installed` | You added a module or changed its source | `terraform init` |
| `Backend configuration changed` | The backend differs from the last init | `-reconfigure` to switch, or `-migrate-state` to copy the state across |
| `Unsupported Terraform Core version` | Your Terraform doesn't match `required_version` | Install the version that the project asks for |
| `AccessDenied` or `UnauthorizedOperation` | Your user isn't allowed to do this | Check who you are with `aws sts get-caller-identity` |
| `VcpuLimitExceeded`, or a limit was exceeded | Your account's quota is too low | Ask for more in the Service Quotas console, or use smaller servers |

**If an apply fails halfway,** don't delete anything by hand. Terraform saved what it finished. Fix the problem and apply again, and it carries on from there.

**Turn on the log** when the message isn't enough.

macOS, Linux and Git Bash:

```bash
TF_LOG=DEBUG terraform plan 2> debug.log
```

PowerShell:

```powershell
$env:TF_LOG = "DEBUG"
terraform plan 2> debug.log
Remove-Item Env:TF_LOG
```

The log can contain secrets. Check it before you share it, and delete it afterwards.

**Avoid provisioners** (`local-exec` and `remote-exec`). Terraform can't see what their scripts did, so it can't plan it or fix it. Use a startup script or your own image.

**Read more:** [Debugging](https://developer.hashicorp.com/terraform/internals/debugging) · [Provisioners](https://developer.hashicorp.com/terraform/language/provisioners)

---

[← Module 7](07-modules.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 9 →](09-eks.md)
