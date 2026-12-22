# Terraform for DevOps · 2027

**Can you prove that a release is safe before you deploy it?** A storefront team needs to add a background worker without breaking its API. Start with a single HTML page. Finish by delivering three tested service configurations, repairing drift and handing a reviewer the evidence.

[Start here · setup and costs](LOCAL-SETUP.md) · [Lab folders](labs) · [Worked solutions](solutions) · [Instructor notes and QA](LOCAL-QA.md)

Designed for first-time infrastructure authors, system administrators and DevOps engineers. Plan for 4 hours 35 minutes of demonstrations and 3–5 hours of independent practice. Each time below covers the demonstration only. Pause to predict the change, run it, then explain what happened. Each module inherits its audience level, directory and USD 0 cost across its lectures. Use the linked starter from the repository root, run commands in order and return to the root between modules. Run commands one at a time. For interactive applies review the plan before confirming. Use only these disposable lab directories.

| Module | Lectures | Deliverable |
|---|---|---|
| [1 · First release](#m1) | 00–05 | A page you can recreate |
| [2 · Inputs](#m2) | 06–09 | A validated QA profile |
| [3 · Multiple services](#m3) | 10–13 | A catalog built from a map |
| [4 · State and recovery](#m4) | 14–17 | A rename without replacement |
| [5 · Modules and tests](#m5) | 18–21 | A reusable service module |
| [6 · Team delivery](#m6) | 22–25 | A reviewed change and backend design |
| [7 · AWS rehearsal](#m7) | 26–28 | A network rule that passes a policy test |
| [8 · Release challenge](#m8) | 29–33 | A tested QA release and rollback drill |

<a id="m1"></a>
## 1 · First release · Beginner

[Starter](labs/02-release) · [Solution](solutions/02-release) · [Plan guide](https://developer.hashicorp.com/terraform/cli/commands/plan)

**00 · Welcome and project preview · 3 min**<br>
For anyone who has copied a configuration and missed a setting. Open the [final ticket](#m8). Point out the API, web and worker files learners will produce. Ask which change should block approval. By the end you will read plans, write modules and prove that a repair worked.

**01 · Prepare your laptop · 9 min**<br>
Follow [SETUP](LOCAL-SETUP.md) from the first command through validation. Identify your CLI version and the provider version separately. The CLI interprets configuration. A provider talks to the target system, here the local filesystem.

**02 · Read your first resource · 7 min**<br>
Run `cd labs/02-release` and `cat main.tf`. HCL is the language Terraform reads. A resource block describes the result you want. In `local_file.release`, the first label tells Terraform what to manage and the second identifies this instance. Predict the filename. Run `terraform providers` and locate hashicorp/local in versions.tf. The version range permits compatible releases while the lock file records the selected build and checksums.

**03 · Preview before writing · 8 min**<br>
Run `terraform fmt -check`, `terraform validate`, then `terraform plan -out=review.tfplan`. Formatting checks style, validation checks configuration, and the plan compares the desired result with current state and provider observations. Find one addition and no deletions. Confirm the page does not exist yet.

**04 · Apply and prove repeatability · 8 min**<br>
Run `terraform apply review.tfplan`. A saved plan executes without another approval prompt. Run `terraform output -raw page`, open generated/index.html in a browser, then run `terraform plan`. Expect release 1 and no changes. Explain why a second run leaves the page alone.

**05 · Ship release 2 and clean up · 9 min**<br>
Change 1 to 2 in the heading. Run `terraform plan`. Find the replacement marker. This provider recreates the file when content changes. Never assume that replacement is safe for a database. Run `terraform apply`, refresh the page and confirm release 2. Run `terraform destroy` and verify the file is gone.

**Check** — Does validate prove the page exists? **Answer** — No. Inspect the page after apply. If the browser shows the old heading, check `cat generated/index.html` and reload the correct path.

*Optional feedback after L05* — If you have a moment, please leave an honest review. Which step helped you most, and where could the explanation be clearer?

<a id="m2"></a>
## 2 · One configuration, different inputs · Beginner

[Starter](labs/03-inputs) · [Solution](solutions/03-inputs) · [Variables](https://developer.hashicorp.com/terraform/language/values/variables)

**06 · Trace a default · 7 min**<br>
Run `cd labs/03-inputs`, `terraform init` and `terraform plan`. Trace stage from its string default through local.name to shop-dev.json. A local names a calculation, while a variable is a value the caller can supply. Predict the default number of replicas.

**07 · Choose QA explicitly · 8 min**<br>
Read qa.tfvars. Run `terraform plan -var-file=qa.tfvars`. Expect shop-qa with two replicas. Now append `-var=replicas=3` to the command and compare. The later command-line value wins. A named file like qa.tfvars needs the explicit flag.

**08 · Reject a bad release · 7 min**<br>
Run `terraform plan -var=stage=prod` and `terraform plan -var=replicas=1.5`. Both must fail. A numeric type accepts fractions, so the rule also checks for whole numbers. Identify the guard that prevents a fifth replica.

**09 · Deliver a machine-readable result · 8 min**<br>
Set replicas to 3 in qa.tfvars. Run `terraform apply -var-file=qa.tfvars`, `terraform output -raw name` and `cat generated/shop-qa.json`. Expect shop-qa and three replicas. jsonencode handles JSON quoting. The file describes capacity without starting three servers. Run `terraform destroy -var-file=qa.tfvars`.

**Check** — Why might you see dev in the plan? **Answer** — Check the filename and pass the QA flag on every run. If validation fails, check spelling and the 1–4 limit.

<a id="m3"></a>
## 3 · Scale from one service to many · Intermediate

[Starter](labs/04-fleet) · [Solution](solutions/04-fleet) · [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each)

**10 · Read a service map · 7 min**<br>
Run `cd labs/04-fleet`, `terraform init` and `terraform console`. Enter `var.services["api"].port` and expect 8080. A map looks up a value by name. An object groups different fields, here a number and a true/false flag.

**11 · Filter before creating · 7 min**<br>
Enter `keys(local.active)` in the console. Explain why the worker is absent. The for expression builds a new map and the if clause skips disabled entries. Type `exit`. Predict how many service files will be created.

**12 · Give each service a stable address · 9 min**<br>
Run `terraform apply` then `terraform state list`. Identify two service addresses and one catalog. count gives numbered instances, useful for interchangeable copies. for_each uses service names, so adding worker preserves the API address. Read `cat generated/catalog.txt`. References to filenames tell Terraform the catalog depends on the services.

**13 · Enable the worker · 9 min**<br>
Set the worker flag to true. Run `terraform plan` and identify the new worker and replacement catalog. Stop if API or web is scheduled for deletion. Apply with `terraform apply`, check `terraform output active` for three names, then `terraform destroy`.

**Check** — Would changing the key api to backend preserve its address? **Answer** — No. Use an explicit move for a rename. If a service is missing, inspect its enabled flag and spelling in the console.

<a id="m4"></a>
## 4 · Diagnose drift and protect state · Intermediate

[Starter](labs/05-state) · [Solution](solutions/05-state) · [Moves](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring) · [Imports](https://developer.hashicorp.com/terraform/language/import)

**14 · Find the managed object · 7 min**<br>
Run `cd labs/05-state`, `terraform init`, `terraform apply` and `terraform state show local_file.release`. Match the address to generated/index.html. State keeps the binding between code and an object. Treat it as sensitive. Inspect it through the CLI and avoid hand edits.

**15 · Investigate an incident · 9 min**<br>
Run `echo changed > generated/index.html` in this lab only. Compare `terraform plan -refresh-only` with `terraform plan`. The first previews recording provider observations. The second proposes restoring the configured page. The local provider can report changed content as a missing object. Apply the normal repair with `terraform apply` and verify the original heading.

**16 · Rename without downtime · 10 min**<br>
Rename the resource label to home and update the output reference. Run `terraform plan` and stop before applying the delete/create pair. Add this block to main.tf.

```hcl
moved {
  from = local_file.release
  to   = local_file.home
}
```

Run `terraform apply` and `terraform state list`. Expect a move to home with zero resource additions or removals. If the old label is undeclared, check the output reference. Keep the old address in the move.

**17 · Choose import, move or repair · 8 min**<br>
Run `terraform plan` to confirm no changes. Use the import guide to sketch how you would adopt an existing unmanaged bucket. Record its provider-specific ID, destination resource and matching configuration. Review the import plan for unintended changes. This is a paper exercise. Run `terraform destroy` for the page.

**Check** — An object is already managed under another address in this state. Import again? **Answer** — Move the binding once. A second binding risks conflicting management.

<a id="m5"></a>
## 5 · Make a reusable module · Intermediate

[Starter](labs/06-modules) · [Solution](solutions/06-modules) · [Module design](https://developer.hashicorp.com/terraform/language/modules/develop) · [Tests](https://developer.hashicorp.com/terraform/language/tests)

**18 · Follow a module call · 8 min**<br>
Run `cd labs/06-modules`, `terraform init` and `cat modules/shop/main.tf`. A module is a directory of Terraform configuration. The root chooses the stage and ports. The child decides how to render each file. Find where api becomes dev-api.json. After changing a module source, initialize again.

**19 · Read the public interface · 7 min**<br>
Run `terraform plan`. Locate module.shop in the addresses and files in the outputs. The parent uses the child's output to read filenames without knowing its internal resource names. Sketch the values flowing from the services input back to the root output.

**20 · Test a requirement before apply · 8 min**<br>
Read inventory.tftest.hcl. Run `terraform test`. Expect one pass. The plan assertion checks the file count and API path. Point to `command = plan`. Other Terraform tests can apply real resources, so review tests before running them.

**21 · Add search without copying resources · 10 min**<br>
Add `search = 8082` to the services map, separated by a comma if inline. Run `terraform test`. Explain the failed count. The ticket now requires three files, so update the expected length to 3 and keep the API path check. Run `terraform fmt`, `terraform test`, `terraform apply` and `terraform output files`. Confirm dev-search.json, then `terraform destroy`.

**Check** — Where should a new port be supplied? **Answer** — In the caller's services map. If a module cannot be found, check the relative source path and rerun init from the root lab.

<a id="m6"></a>
## 6 · Work safely with a team · Applied intermediate

Continue in [the M5 directory](labs/06-modules) on your practice branch. For a standalone start use `cd solutions/06-modules` and `terraform init`. [Sensitive data](https://developer.hashicorp.com/terraform/language/manage-sensitive-data) · [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3)

**22 · Review a pull request locally · 8 min**<br>
Run `git diff -- main.tf inventory.tftest.hcl`. Review the search change together with its test. Run `terraform fmt -check -recursive`, `terraform validate` and `terraform test`. These are the first checks for continuous integration (CI), where a runner repeats checks for a commit. Explain which command catches incorrect service counts. A standalone solution starts with an empty diff.

**23 · Keep secrets out of Git · 8 min**<br>
Run `terraform plan -out=review.tfplan` then `git check-ignore review.tfplan terraform.tfstate .terraform/`. Expect all three paths. Verify `git ls-files .terraform.lock.hcl` returns the lock file. Sensitive values can be hidden on screen and still persist in state or plans. Use short-lived identity for automation, restricted storage for artifacts and ephemeral values where supported. Never paste a plan into a public issue.

**24 · Design state for two teams · 10 min**<br>
Open the S3 guide. Draw separate dev and production root directories with separate state keys and permissions. Mark who can write each key. Enable bucket versioning for recovery and identify `use_lockfile = true` for S3 locking. A lock coordinates writers to the same state. It cannot isolate two environments managing the same object. No bucket is created. If a lock blocks a write, verify who owns the run before intervening.

**25 · Decide whether to approve · 9 min**<br>
Run `terraform show review.tfplan`. With M5 cleaned up, expect creates only. Fill in the [review form](REVIEW.md). Simulate a teammate changing the commit. Reject the old artifact and run a fresh plan. For a real deployment, review trusted code, restrict apply to an approved runner, serialize by state, apply the reviewed plan for that commit and verify again. This exercise stops before deployment.

**Check** — Can CI apply a plan from yesterday after a merge? **Answer** — Generate and approve a fresh plan for the merged revision. If Git shows a plan as tracked, stop and investigate before pushing. Ignore rules do not untrack files.

<a id="m7"></a>
## 7 · Catch an AWS exposure before deployment · Advanced practice

[Starter](labs/07-aws) · [Solution](solutions/07-aws) · [Mocking](https://developer.hashicorp.com/terraform/language/tests/mocking)

**26 · Read the network ticket · 8 min**<br>
Run `cd labs/07-aws`, `cat main.tf` and `cat network.tftest.hcl`. Only TCP 443 from the designated 10.0.0.0/8 training network is permitted. A security group filters traffic. An ingress rule controls incoming connections. Trace the group ID reference. The VPC ID is fictional. Use only init, validate, fmt and test here. Never run a standalone plan, apply or destroy in this lab.

**27 · Reproduce the policy failure · 8 min**<br>
Run `terraform init`, `terraform validate` and `terraform test`. Expect valid syntax followed by a failed assertion. The starter range 0.0.0.0/0 covers every IPv4 address. A mock supplies provider behavior for the test without authenticating to AWS. If prompted for credentials, stop and verify the command and mock file.

**28 · Repair and challenge the guardrail · 8 min**<br>
Restrict cidr_ipv4 to the ticket range. Run `terraform test` for one pass. Temporarily change the upper port to 444, predict the failure, test and restore 443. Run `terraform fmt` and retest. Never weaken the assertion to accept the mistake.

**Check** — Does a passing mock prove live connectivity? **Answer** — No. Credentials, routes, existing rules and live API behavior remain untested. A second ingress resource would also need coverage.

<a id="m8"></a>
## 8 · Capstone — the Friday QA release · Independent practice

[Starter](labs/08-capstone) · [Review form](REVIEW.md) · [Solution after your attempt](solutions/08-capstone)

**29 · Translate a ticket into acceptance criteria · 6 min**<br>
Run `cd labs/08-capstone`, `terraform init` and `terraform test`. The current caller still describes dev. Expect failed assertions. Write down the three required QA files and ports before editing. Keep the existing tests and module unchanged.

| Service | Port | File under generated/ |
|---|---:|---|
| api | 8080 | qa-api.json |
| web | 8081 | qa-web.json |
| worker | 9090 | qa-worker.json |

**30 · Implement and review · 12 min**<br>
Edit the root call. Run `terraform fmt`, `terraform validate`, `terraform test` and `terraform plan -out=qa.tfplan`. Expect one passing test, three creates and no deletes from a clean start. If the names are wrong, inspect stage. If the ports fail, check the map values are numbers. Record the plan totals.

**31 · Deploy and recover · 12 min**<br>
Run `terraform apply qa.tfplan`, `terraform output files` and `cat generated/qa-worker.json`. Verify worker, qa and 9090. Simulate an operator mistake with `echo broken > generated/qa-worker.json`. Run `terraform plan`. Verify only the worker needs repair. Run `terraform apply`, inspect the file again and run `terraform plan -detailed-exitcode` followed immediately by `echo $?`. Expect 0 for no changes, 2 for differences or 1 for an error.

**32 · Roll back and hand over · 10 min**<br>
Temporarily remove worker from the caller. Run `terraform plan` and identify one deletion. The original release test should now fail. In this disposable drill, simulate an authorized rollback by running `terraform apply` only after confirming the worker is the sole deletion. Restore worker, rerun the test and apply. Run `terraform plan` again to verify no changes. Complete the review form, run `terraform destroy` and verify empty state with `terraform state list`.

**Pass criteria** — Demonstrate all five items. Show a passing unchanged test, correct JSON for all three services, a worker-only repair, a reviewed rollback followed by a clean re-plan after restoration, and empty state after cleanup. Repeat any missed step before signing off.

**33 · Congratulations and next steps · 3 min**<br>
You can now turn a ticket into a reviewed change, explain its impact and recover from drift. Show the completed review and compare it with the single page in L02. For your portfolio, add a staging caller with separate state and a test that rejects duplicate ports. Before using a real cloud account, practice with a mentor in a budgeted sandbox and verify access, state recovery and cleanup.

## Scope for 2027

Prioritize readable changes, state ownership, reusable interfaces and proof of safe delivery. Treat AI-generated HCL like any proposed change. Verify provider arguments, test failure paths and review every deletion. Provider development, complex provisioners, multi-cloud orchestration and certification trivia are outside this path. Recheck versions and provider behavior before each cohort.
