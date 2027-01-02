[← Module 12](12-advanced-patterns.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 14 →](14-finish.md)

# Module 13: Run Terraform in a team

You move Terraform from your laptop to a pipeline, with reviews, rules and safe upgrades.

**Code:** [.github/workflows](../.github/workflows/terraform.yml), [capstone/bootstrap](../capstone/bootstrap), [capstone/policy](../capstone/policy), [labs/13-query](../labs/13-query) and [labs/13-hcp-terraform](../labs/13-hcp-terraform) · **Cost:** about $0.36 an hour while the store runs. Lectures 13.1, 13.4, 13.5 and 13.6 work without it.

**Lectures**

- [13.1 Organize a real repository](#131-organize-a-real-repository)
- [13.2 Apply exactly what you reviewed](#132-apply-exactly-what-you-reviewed)
- [13.3 Terraform in CI/CD](#133-terraform-in-cicd)
- [13.4 Rules for every plan](#134-rules-for-every-plan)
- [13.5 Terraform as a service](#135-terraform-as-a-service)
- [13.6 Find unmanaged resources](#136-find-unmanaged-resources)
- [13.7 Upgrade safely](#137-upgrade-safely)
- [13.8 Recap and practice](#138-recap-and-practice)

## 13.1 Organize a real repository

**New term: repository structure.** How the folders and files are arranged.

A new colleague opens your repository. Where is the network? What may they change without fear? If they have to ask you, the folders don't do their job.

A kitchen has a simple rule: what you use every day is at the front. In Terraform it is similar. **Things that change together live together. Things that change at a different speed get their own folder and state.**

| Folder | What it holds | How often it changes |
|---|---|---|
| [modules](../capstone/modules) | Seven building blocks: vpc, web, s3-bucket, eks, database, orders, pod-identity | When you improve one |
| [bootstrap](../capstone/bootstrap) | The state bucket, and the roles for GitHub Actions | Once |
| [domain](../capstone/domain) | Optional: the DNS zone and the certificate | Once, and you keep it |
| [infra](../capstone/infra) | Network, servers, cluster, database, queue | Rarely |
| [platform](../capstone/platform) | Software on the cluster | Often |
| [edge](../capstone/edge) | CloudFront, firewall and alarms | Sometimes |
| [policy](../capstone/policy) | Rules that every plan must follow | Rarely |

Five of these are **layers**, each with its own state. `domain` is [optional](optional-domain.md):

```mermaid
flowchart LR
  bootstrap --> infra --> platform --> edge
  bootstrap -.-> domain["domain (optional)"] -.-> infra
```

You build from left to right, and destroy from right to left.

**Inside each layer, the same files:**

| File | Holds |
|---|---|
| `providers.tf` | Versions, backend and providers |
| `variables.tf`, `outputs.tf` | What goes in and out |
| `main.tf`, or files named after what they hold | The resources and modules |
| `envs/` | The values and the backend for dev and prod |

**Commit** the code, `.terraform.lock.hcl` and the `envs` files. **Never commit** state files, `.terraform`, saved plans or secrets. See [.gitignore](../.gitignore).

**One repository or several?** Start with one. Move the modules to their own repository when a second team wants to use them, and give them versions.

**Try it.** Someone asks for a longer password in the database, a new web page, and a new alarm. In which folder do you make each change? Which state does it touch?

<details>
<summary>Compare your answer</summary>

| Request | Change in | State |
|---|---|---|
| Longer password | `modules/database` | `infra` |
| New web page | `platform/site` | `platform` |
| New alarm | `edge/monitoring.tf` | `edge` |

</details>

**Read more:** [Style guide](https://developer.hashicorp.com/terraform/language/style)

## 13.2 Apply exactly what you reviewed

**New term: saved plan.** A file with the exact changes that Terraform will make.

You run a plan at ten, and a colleague approves it. At eleven you run `terraform apply`, and Terraform makes a **new** plan. In that hour somebody changed something. So you apply something that nobody has approved.

It is like a contract. You sign a certain piece of paper, not "whatever is in it by then".

**Step 1. Save the plan**

```bash
cd capstone/infra       # from the top of the repository
terraform init -reconfigure -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars -out=dev.tfplan
```

**Step 2. Read it,** as text or as JSON for programs:

```bash
terraform show dev.tfplan
terraform show -json dev.tfplan > plan.json
```

**Step 3. Apply this file**

```bash
terraform apply dev.tfplan
```

There is no question, and no variable file. Everything is in the plan already.

**And if the state has changed in the meantime?** Try to apply the same file again:

```text
Error: Saved plan is stale
```

Terraform refuses, and that is the point. Make a new plan and review it again.

> A saved plan can contain secrets as plain text. Don't share it, and delete it when you are done: `rm dev.tfplan plan.json`. Git ignores both here.

**Read more:** [plan -out](https://developer.hashicorp.com/terraform/cli/commands/plan) · [Apply a saved plan](https://developer.hashicorp.com/terraform/cli/commands/apply) · [show](https://developer.hashicorp.com/terraform/cli/commands/show)

## 13.3 Terraform in CI/CD

**New term: OIDC.** A way for GitHub to prove to AWS who it is, with no stored keys.

As long as Terraform runs on your laptop, everything depends on you: your version, your permissions, your internet connection. And nobody sees what you did. A pipeline does it the same way every time, and in public.

```mermaid
flowchart LR
  pr[Pull request] --> check[Checks and tests] --> plan[Plan] --> review[Review] --> merge[Merge] --> approve[Approve] --> apply[Apply]
```

**How does the pipeline sign in?** You could save an AWS key in GitHub. But keys leak, and this one could do everything. With OIDC, GitHub gives each job a signed note that says which repository it comes from. AWS checks the note, and gives back credentials that end by themselves. Like a day pass at the reception, and not a copy of the key.

| Role | Can do | Works only for |
|---|---|---|
| `tfcourse-github-plan` | Read, including the database password for the plan | Pull requests |
| `tfcourse-github-apply` | Everything, because this is a training account | The environment called `dev` |

The roles are in [bootstrap/github.tf](../capstone/bootstrap/github.tf).

**Step 1. Use your own repository.** The pipeline needs your state bucket, your ARN and your internet address in the files under `capstone`. Create a **private** repository, so that those details aren't public, and push the code to it:

```bash
git remote rename origin course
git remote add origin https://github.com/OWNER/REPO.git
git add -A
git commit -m "Use my own values"
git push -u origin main
```

**Step 2. Find your repository's subject.** This uses the [GitHub CLI](https://cli.github.com):

```bash
gh api repos/OWNER/REPO --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

Repositories created after 15 July 2026 use this longer format with ID numbers. Older ones use `repo:OWNER/REPO`.

**Step 3. Create the roles**

```bash
cd capstone/bootstrap
terraform init
terraform apply -var='github_subject_prefix=repo:OWNER@OWNER_ID/REPO@REPO_ID'
terraform output github_role_arns
```

**If it says `EntityAlreadyExists`** for the OpenID Connect provider, another project in your account already signs in from GitHub. An account can have only one provider for it. Use that one, and add this to the command:

```bash
-var="github_provider_exists=true"
```

If you used the state bucket from module 4, this folder has no state yet, so it also creates a second, empty state bucket. You can ignore it.

**Step 4. Set up GitHub.** In your repository's settings:

1. Under **Secrets and variables**, then **Actions**, then **Variables**, add `AWS_PLAN_ROLE_ARN` and `AWS_APPLY_ROLE_ARN` with the two ARNs. They aren't secret.
2. Under **Environments**, create `dev` and add yourself as a required reviewer, so that every apply waits for a person.

> On a free GitHub plan, required reviewers work only in public repositories. In a private one, every merge that changes `infra` or a module applies without waiting.

**Step 5. Try it.** In `capstone/infra/envs/dev.tfvars`, change `max` under `web_capacity` from 4 to 5, and open a pull request:

```bash
git switch -c more-web-servers
git commit -am "Allow five web servers"
git push -u origin more-web-servers
gh pr create --fill
```

The [workflow](../.github/workflows/terraform.yml) has three jobs:

| Job | When | What it does |
|---|---|---|
| `check` | Always | Checks the layout, tests the modules and the rules |
| `plan` | On a pull request | Plans `capstone/infra` for dev, and checks the plan against the rules from the next lecture |
| `apply` | After a merge to `main` | Applies `capstone/infra` for dev |

`plan` and `apply` are skipped until you add the variables in step 4.

**Good to know**

- The `apply` job makes a new plan after the merge, and applies that saved plan at once. The plan you read in the pull request is for the review.
- The pipeline covers `infra` only. Extending it to `platform` is a good exercise. The role then needs access to the cluster, and a way to reach it.

**Read more:** [OIDC in AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws) · [Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform)

## 13.4 Rules for every plan

**New term: policy as code.** Company rules in a file, which a program checks on every plan.

Your company says: no database may be public, and everything needs tags. It is on a wiki page. Who checks it on a Friday evening, in a plan with 200 lines? A tired reviewer misses it. A program doesn't.

Think of the scanner at the airport. Everybody goes through it, and nobody has to remember the rules.

In module 8 you wrote checks into your modules. These rules are different: **they are outside the code, and apply to every project,** also to one whose author never heard of them.

We use **Conftest**, a free tool. Its rules are written in a small language called Rego. From [capstone/policy/terraform.rego](../capstone/policy/terraform.rego):

```rego
# Rule 1: no database may have a public address.
deny contains message if {
	some change in changes
	change.type == "aws_db_instance"
	change.change.after.publicly_accessible == true
	message := sprintf("%s: a database must not be public", [change.address])
}
```

Read it as: refuse, if there is a change to a database, and it would be public afterwards. The second rule looks for missing tags.

**Step 1.** Install Conftest from its [install page](https://www.conftest.dev/install/).

**Step 2. Test the rules themselves.** No AWS account is needed:

```bash
conftest verify --policy capstone/policy       # from the top of the repository
```

**Step 3. Check a real plan**

```bash
cd capstone/infra
terraform plan -var-file=envs/dev.tfvars -out=dev.tfplan
terraform show -json dev.tfplan > plan.json
conftest test plan.json --policy ../policy
rm dev.tfplan plan.json
```

**Step 4. Break a rule.** In `providers.tf`, delete the line with `Environment` from `default_tags`, and repeat step 3. You see one `FAIL` for each resource that would lose the tag. Undo it with `git checkout -- providers.tf`.

**Other tools do the same job:**

| Tool | Good to know |
|---|---|
| Conftest | Free, runs anywhere, and also checks Kubernetes and Docker files |
| Terraform Policy | HashiCorp's own, new in Terraform 1.17. It needs HCP Terraform. |
| Sentinel | HashiCorp's older one, in HCP Terraform and Terraform Enterprise |

Start with two or three rules that really matter. A hundred rules only teach people to look for ways around them.

**Read more:** [Conftest](https://www.conftest.dev) · [Rego](https://www.openpolicyagent.org/docs/policy-language) · [Plan as JSON](https://developer.hashicorp.com/terraform/internals/json-format)

## 13.5 Terraform as a service

**New terms**

- **HCP Terraform:** HashiCorp's service that keeps your state and runs Terraform for you.
- **Remote run:** the plan and apply run there, not on your computer.
- **Variable set:** variables that several workspaces share.

Look at what you built yourself so far: a state bucket, locks, a pipeline, roles and approvals. That works well, but somebody has to look after it. You can cook at home, or go to a restaurant. HCP Terraform is the restaurant.

| You built | HCP Terraform has |
|---|---|
| S3 bucket with locking | State storage with history |
| GitHub Actions | Remote runs, with approval in the browser |
| OIDC roles | The same idea, called dynamic credentials |
| `tfvars` files | Variables and variable sets |

> A **workspace** in HCP Terraform is a whole project with its own state, variables and permissions. It isn't the same as the workspaces from lecture 8.2.

Our example is one small bucket, so it costs almost nothing. There is a free plan. Check the [current plans](https://developer.hashicorp.com/terraform/cloud-docs/overview) before you sign up.

**Step 1.** Create an account and an organization at [app.terraform.io](https://app.terraform.io). Then sign in on your computer:

```bash
terraform login
```

**Step 2. Create the AWS role** that HCP Terraform may use. This runs on your computer:

```bash
cd labs/13-hcp-terraform/role      # from the top of the repository
terraform init
terraform apply -var="organization=YOUR_ORGANIZATION"
terraform output -raw role_arn
```

It works like the GitHub role: a signed note, no keys, and only for one workspace.

**Step 3. Create a variable set** in your organization's settings, with two **environment** variables, and share it with all workspaces:

| Name | Value |
|---|---|
| `TFC_AWS_PROVIDER_AUTH` | `true` |
| `TFC_AWS_RUN_ROLE_ARN` | The ARN from step 2 |

**Step 4. Connect the project.** Open [labs/13-hcp-terraform/main.tf](../labs/13-hcp-terraform/main.tf), and enter your organization. The `cloud` block replaces the `backend` block:

```hcl
  cloud {
    organization = "YOUR_ORGANIZATION"

    workspaces {
      name = "tfcourse-hcp"
    }
  }
```

```bash
cd ..                              # labs/13-hcp-terraform
terraform init                     # creates the workspace
terraform apply
```

You see the output here, but it runs there. Open the link in the output, and look at the run, the state and the variables in the browser.

**Step 5. Clean up**

```bash
terraform destroy
cd role
terraform destroy -var="organization=YOUR_ORGANIZATION"
```

**If AWS refuses the role,** compare the names of the organization, project and workspace with the role's trust policy. Upper and lower case count.

**Read more:** [HCP Terraform](https://developer.hashicorp.com/terraform/cloud-docs) · [cloud block](https://developer.hashicorp.com/terraform/cli/cloud/settings) · [Dynamic credentials for AWS](https://developer.hashicorp.com/terraform/cloud-docs/dynamic-provider-credentials/aws-configuration)

## 13.6 Find unmanaged resources

**New terms**

- **terraform query:** a command that searches AWS for existing resources.
- **list block:** says what to search for.

In lecture 4.5 you imported one bucket, and you knew its name. At a new job you have forty, made by hand over the years, and no list. Before you can bring order to a room, you have to know what is in it.

**The search** is in a file that ends in `.tfquery.hcl`. From [labs/13-query](../labs/13-query/buckets.tfquery.hcl):

```hcl
# Lists the S3 buckets in this account and Region. It changes nothing.
list "aws_s3_bucket" "all" {
  provider = aws
  limit    = 50
}
```

**Step 1. Make something to find.** Pretend that somebody did this long ago:

```bash
aws s3 mb "s3://tfcourse-old-$(date +%s)" --region us-east-1
```

**Step 2. Search**

```bash
cd labs/13-query        # from the top of the repository
terraform init
terraform query
```

You see one line for each bucket. Which ones do you know?

**Step 3. Let Terraform write the code**

```bash
terraform query -generate-config-out=found.tf
```

`found.tf` has an `import` block and a `resource` block for **every** bucket it found.

**Step 4. Clean the file up. This is the real work.** Delete the blocks of all buckets that another project manages, such as your state bucket. **One resource belongs to one state only.** Give the rest good names, and delete lines you don't need.

```bash
terraform plan          # should say: 1 to import, 0 to add, 0 to destroy
terraform apply
```

**Step 5. Clean up.** Look at the plan carefully. Only your old test bucket may be in it:

```bash
terraform destroy
rm found.tf
```

Not every resource type can be searched yet. The provider documentation has a section called **List Resources**.

**Read more:** [Import in bulk](https://developer.hashicorp.com/terraform/language/import/bulk) · [query command](https://developer.hashicorp.com/terraform/cli/commands/query) · [list block](https://developer.hashicorp.com/terraform/language/block/tfquery/list)

## 13.7 Upgrade safely

**New term: upgrade workflow.** The same steps for every upgrade: read, change one thing, plan, try it in dev, then prod.

New versions come every week. If you never upgrade, one day you have to jump over three years at once, and that hurts. If you upgrade everything on a Friday, that hurts too. Go up the stairs, one step at a time.

**Three rules**

1. One thing at a time, in its own pull request.
2. Dev first, then prod.
3. Read the upgrade guide before every new major version.

**Upgrade a provider**

```bash
cd capstone/infra       # from the top of the repository
terraform init -upgrade -backend-config=envs/dev.backend.hcl
git diff .terraform.lock.hcl
terraform plan -var-file=envs/dev.tfvars
```

`~> 6.75` allows every version 6 from 6.75 on, but not 7. If the plan shows no changes, commit the lock file. For version 7 you would change the constraint, and read the guide first.

**Upgrade Terraform.** Install the new version, plan, and then change `required_version` and the version in the pipeline. The state is written in the new format, so everybody in the team moves together.

**Upgrade the cluster.** Our cluster runs Kubernetes 1.36, so that you can practice this. EKS allows only one version at a time.

**Step 1. Ask AWS about problems**

```bash
aws eks list-insights --cluster-name tfcourse-dev --region us-east-1 \
  --query "insights[].[name,insightStatus.status]" --output table
```

**Step 2. Change one line** in `capstone/infra/envs/dev.tfvars`:

```hcl
kubernetes_version = "1.37"
```

**Step 3. Plan**

```bash
terraform plan -var-file=envs/dev.tfvars
```

Look for `~`, update in place. **If the plan says that the cluster must be replaced, stop.** That would delete it.

**Step 4. Apply**

```bash
terraform apply -var-file=envs/dev.tfvars
kubectl get nodes       # the VERSION column shows 1.37 when it is done
```

The control plane goes first, then the add-ons and the nodes, one node at a time. This can take half an hour or more. **You can't go back to the old version,** which is one more reason to start with dev.

**Read more:** [Upgrade guides](https://developer.hashicorp.com/terraform/language/upgrade-guides) · [Dependency lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock) · [Update an EKS cluster](https://docs.aws.amazon.com/eks/latest/userguide/update-cluster.html)

## 13.8 Recap and practice

**What you learned**

- Folders follow how often things change, and each layer has its own state.
- A saved plan is applied exactly as you reviewed it.
- The pipeline signs in with OIDC, and has no keys.
- Rules in code check every plan.
- HCP Terraform does much of this as a service.
- `terraform query` finds what nobody manages yet.
- Upgrade often, in small steps.

**Your turn.** Open a pull request that breaks a rule. You need the pipeline from lecture 13.3:

1. Make a branch called `public-database`.
2. Make two changes: in `capstone/modules/database/main.tf`, change `publicly_accessible` to `true`, and in `capstone/infra/envs/dev.tfvars`, change `max` under `web_capacity` by one.
3. Commit, push, and open a pull request.
4. Open the failed check on GitHub. Which job stopped, and what does the message say?
5. Undo only `publicly_accessible` on the same branch, and push again. When the checks are green, merge.

No AWS account or pipeline? Do step 2, and check a plan on your own computer, as in lecture 13.4. You need an account for the plan, but nothing is created.

<details>
<summary>Compare your answer</summary>

`check` passes, because the code is correct Terraform. `plan` fails in its last step:

```text
FAIL - plan.json - main - module.database.aws_db_instance.this: a database must not be public
```

Why the second change? If you undo everything, the pull request has no changes left in `capstone`, and GitHub starts no checks.

The plan itself was fine for AWS. Only your company's rule stopped it.

To make sure that nobody merges with a failed check, protect the branch in the repository's settings, and make the checks required.

</details>

**Next:** in module 14 you build the whole store yourself.

---

[← Module 12](12-advanced-patterns.md) · [Course home](../README.md) · [Command reference](command-reference.md) · [Module 14 →](14-finish.md)
