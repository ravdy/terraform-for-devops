[Course home](../README.md)

# Command reference

Every important command from the course, on one page. The number tells you which lecture explains it.

## Everyday Terraform

| Command | What it does | Lecture |
|---|---|---|
| `terraform init` | Downloads providers and modules, and connects to the state | [1.6](01-start-here.md#16-the-terraform-workflow) |
| `terraform plan` | Shows what would change | [1.6](01-start-here.md#16-the-terraform-workflow) |
| `terraform apply` | Makes the changes, after you type `yes` | [1.6](01-start-here.md#16-the-terraform-workflow) |
| `terraform destroy` | Deletes everything in this project | [1.6](01-start-here.md#16-the-terraform-workflow) |
| `terraform fmt -recursive` | Tidies the layout of every file | [8.5](08-environments-and-quality.md#85-find-mistakes-without-running) |
| `terraform validate` | Finds mistakes without contacting AWS | [8.5](08-environments-and-quality.md#85-find-mistakes-without-running) |
| `terraform console` | Lets you try expressions | [5.4](05-dynamic-code.md#54-calculate-dont-type) |
| `terraform output` | Shows the outputs | [3.6](03-terraform-language.md#36-show-results-with-outputs) |
| `terraform output -raw NAME` | Shows one value with no quotes | [9.4](09-larger-modules.md#94-use-outputs-outside-terraform) |
| `terraform output -json NAME` | Shows a value for other programs | [9.4](09-larger-modules.md#94-use-outputs-outside-terraform) |

## Plan signs

| Sign | Meaning |
|---|---|
| `+` | Create |
| `~` | Update in place |
| `-` | Destroy |
| `-/+` | Replace: destroy, then create |
| `+/-` | Replace: create, then destroy |
| `<=` | Read a data source |

See [lecture 2.3](02-first-resource.md#23-read-a-plan-like-an-engineer) and [lecture 6.5](06-control-changes.md#65-replace-without-downtime).

## Options

| Command | What it does | Lecture |
|---|---|---|
| `terraform init -upgrade` | Moves to the newest allowed versions | [3.2](03-terraform-language.md#32-pin-your-versions), [13.7](13-team.md#137-upgrade-safely) |
| `terraform init -migrate-state` | Copies the state to a new backend | [4.2](04-state.md#42-share-and-lock-state) |
| `terraform init -backend-config=FILE` | Fills in the open parts of the backend | [8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code) |
| `terraform init -reconfigure` | Switches backend without copying | [8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code) |
| `terraform plan -var="NAME=VALUE"` | Sets one variable | [3.4](03-terraform-language.md#34-input-variables) |
| `terraform plan -var-file=FILE` | Sets variables from a file | [3.4](03-terraform-language.md#34-input-variables) |
| `terraform plan -out=FILE` | Saves the plan | [13.2](13-team.md#132-apply-exactly-what-you-reviewed) |
| `terraform show FILE` | Shows a saved plan | [13.2](13-team.md#132-apply-exactly-what-you-reviewed) |
| `terraform apply FILE` | Applies a saved plan, with no question | [13.2](13-team.md#132-apply-exactly-what-you-reviewed) |
| `terraform plan -refresh-only` | Shows drift only | [4.4](04-state.md#44-find-and-fix-drift) |
| `terraform apply -replace=ADDRESS` | Rebuilds one resource | [4.4](04-state.md#44-find-and-fix-drift) |
| `terraform apply -target=ADDRESS` | Applies one resource. For special cases only. | [12.1](12-advanced-patterns.md#121-apply-in-two-steps) |
| `terraform apply -invoke=ACTION` | Runs one action | [11.9](11-safe-data.md#119-run-a-task-after-apply) |

## State

| Command | What it does | Lecture |
|---|---|---|
| `terraform state list` | Lists every resource in the state | [4.3](04-state.md#43-find-a-resource-by-its-address) |
| `terraform state show ADDRESS` | Shows one resource | [4.3](04-state.md#43-find-a-resource-by-its-address) |
| `terraform force-unlock LOCK_ID` | Removes a lock that was left behind | [8.8](08-environments-and-quality.md#88-debug-like-a-professional) |
| `terraform plan -generate-config-out=FILE` | Writes code for resources you import | [4.5](04-state.md#45-bring-existing-resources-in) |
| `terraform query` | Searches AWS for existing resources | [13.6](13-team.md#136-find-unmanaged-resources) |
| `terraform query -generate-config-out=FILE` | Writes code for everything it found | [13.6](13-team.md#136-find-unmanaged-resources) |
| `terraform workspace new NAME` | Makes a second state for the same folder | [8.2](08-environments-and-quality.md#82-when-to-use-workspaces) |

**In code,** use an `import`, `moved` or `removed` block to bring in, rename or let go of a resource. See lectures [4.5](04-state.md#45-bring-existing-resources-in), [4.6](04-state.md#46-rename-without-destroying) and [4.7](04-state.md#47-let-go-of-a-resource).

## Tests, rules and debugging

| Command | What it does | Lecture |
|---|---|---|
| `terraform test` | Runs the tests of a module | [8.6](08-environments-and-quality.md#86-test-your-modules) |
| `tflint --init`, then `tflint --recursive` | Scans for likely mistakes | [8.5](08-environments-and-quality.md#85-find-mistakes-without-running) |
| `conftest test plan.json --policy FOLDER` | Checks a plan against your rules | [13.4](13-team.md#134-rules-for-every-plan) |
| `terraform graph -format=mermaid` | Draws the dependency graph | [5.1](05-dynamic-code.md#51-how-terraform-finds-the-order) |
| `terraform providers schema -json` | Lists everything a provider offers | [9.1](09-larger-modules.md#91-read-provider-documentation) |
| `TF_LOG=DEBUG terraform plan 2> debug.log` | Writes a detailed log | [8.8](08-environments-and-quality.md#88-debug-like-a-professional) |

## Switch environment

Run these in `capstone/infra`, `platform`, `edge` or `domain`:

```bash
# Dev
terraform init -reconfigure -backend-config=envs/dev.backend.hcl
terraform plan -var-file=envs/dev.tfvars

# Prod
terraform init -reconfigure -backend-config=envs/prod.backend.hcl
terraform plan -var-file=envs/prod.tfvars
```

## AWS

| Command | What it does | Lecture |
|---|---|---|
| `aws login` | Signs in with temporary credentials | [2.1](02-first-resource.md#21-how-terraform-signs-in-to-aws) |
| `aws sts get-caller-identity` | Shows which account and user you are | [2.1](02-first-resource.md#21-how-terraform-signs-in-to-aws) |
| `aws s3 ls` | Lists your buckets | [2.2](02-first-resource.md#22-write-your-first-resource) |
| `aws eks update-kubeconfig --name tfcourse-dev --region us-east-1` | Connects kubectl to the cluster | [9.4](09-larger-modules.md#94-use-outputs-outside-terraform) |
| `aws logs tail LOG_GROUP --since 1h` | Shows recent log lines | [11.7](11-safe-data.md#117-package-and-deploy-code) |
| `aws cloudfront create-invalidation --distribution-id ID --paths "/*"` | Clears the cache | [12.5](12-advanced-patterns.md#125-one-map-many-sites) |

## Kubernetes

| Command | What it does | Lecture |
|---|---|---|
| `kubectl get nodes` | Lists the servers in the cluster | [9.4](09-larger-modules.md#94-use-outputs-outside-terraform) |
| `kubectl get pods -n store` | Lists the app's pods | [10.6](10-several-providers.md#106-roll-out-on-change) |
| `kubectl describe pod POD_NAME -n store` | Shows why a pod doesn't start | [10.6](10-several-providers.md#106-roll-out-on-change) |
| `kubectl logs -n store -l app=store-api` | Shows the order service's log | [11.4](11-safe-data.md#114-feature-switches) |
| `kubectl rollout status deployment/store -n store` | Waits for a new version | [10.6](10-several-providers.md#106-roll-out-on-change) |
