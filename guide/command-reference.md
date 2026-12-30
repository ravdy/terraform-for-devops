[Course home](../README.md)

# Command reference

Every command from the course, on one page. The lecture number tells you where it is explained.

## Everyday Terraform

| Command | What it does | Lecture |
|---|---|---|
| `terraform init` | Downloads providers and modules, and connects to the state | [2.4](02-first-resource.md#24-init-plan-and-apply) |
| `terraform fmt -recursive` | Tidies the layout of every file | [8.3](08-environments-and-quality.md#83-format-validate-and-lint) |
| `terraform validate` | Finds mistakes without contacting AWS | [8.3](08-environments-and-quality.md#83-format-validate-and-lint) |
| `terraform plan` | Shows what would change | [2.4](02-first-resource.md#24-init-plan-and-apply) |
| `terraform apply` | Makes the changes, after you type `yes` | [2.4](02-first-resource.md#24-init-plan-and-apply) |
| `terraform destroy` | Deletes everything in this project | [2.5](02-first-resource.md#25-change-it-then-destroy-it) |
| `terraform output` | Shows the outputs | [3.5](03-terraform-language.md#35-locals-and-outputs) |
| `terraform output -raw NAME` | Shows one value with no quotes | [3.5](03-terraform-language.md#35-locals-and-outputs) |
| `terraform console` | Lets you try expressions | [3.5](03-terraform-language.md#35-locals-and-outputs) |

## Plan signs

| Sign | Meaning |
|---|---|
| `+` | Create |
| `~` | Update in place |
| `-` | Destroy |
| `-/+` | Replace: destroy, then create |
| `+/-` | Replace: create, then destroy |
| `<=` | Read a data source |

## Options

| Command | What it does | Lecture |
|---|---|---|
| `terraform init -upgrade` | Moves to the newest allowed versions | [3.2](03-terraform-language.md#32-providers-and-versions) |
| `terraform init -backend-config=FILE` | Connects to the state named in a file | [4.2](04-state.md#42-share-state-in-s3) |
| `terraform init -migrate-state` | Copies the state to a new backend | [4.2](04-state.md#42-share-state-in-s3) |
| `terraform init -reconfigure` | Switches backend without copying | [8.1](08-environments-and-quality.md#81-dev-and-prod-from-the-same-code) |
| `terraform plan -var="NAME=VALUE"` | Sets one variable | [3.4](03-terraform-language.md#34-input-variables) |
| `terraform plan -var-file=FILE` | Sets variables from a file | [3.4](03-terraform-language.md#34-input-variables) |
| `terraform plan -out=FILE` | Saves the plan | [13.2](13-capstone.md#132-deploy-from-an-empty-account) |
| `terraform apply FILE` | Applies a saved plan, with no question | [13.2](13-capstone.md#132-deploy-from-an-empty-account) |
| `terraform plan -refresh-only` | Shows drift only | [4.4](04-state.md#44-drift) |
| `terraform apply -replace=ADDRESS` | Rebuilds one resource | [4.4](04-state.md#44-drift) |
| `terraform apply -target=ADDRESS` | Applies one resource. For special cases only. | [12.1](12-domain-security-monitoring.md#121-give-the-app-a-real-name) |

## State

| Command | What it does | Lecture |
|---|---|---|
| `terraform state list` | Lists every resource in the state | [4.3](04-state.md#43-look-inside-state) |
| `terraform state show ADDRESS` | Shows one resource | [4.3](04-state.md#43-look-inside-state) |
| `terraform state mv OLD NEW` | Renames a resource in the state | [4.3](04-state.md#43-look-inside-state) |
| `terraform force-unlock LOCK_ID` | Removes a lock that was left behind | [4.3](04-state.md#43-look-inside-state) |
| `terraform plan -generate-config-out=FILE` | Writes code for resources you import | [4.5](04-state.md#45-import-move-and-remove) |

## Tests and debugging

| Command | What it does | Lecture |
|---|---|---|
| `terraform test` | Runs the tests of a module | [8.4](08-environments-and-quality.md#84-test-your-modules) |
| `tflint --init`, then `tflint --recursive` | Scans for likely mistakes | [8.3](08-environments-and-quality.md#83-format-validate-and-lint) |
| `terraform graph -format=mermaid` | Draws the dependency graph | [5.2](05-vpc.md#52-vpc-internet-gateway-and-dependencies) |
| `TF_LOG=DEBUG terraform plan 2> debug.log` | Writes a detailed log | [8.5](08-environments-and-quality.md#85-when-things-go-wrong) |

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
| `aws login` | Signs in with temporary credentials | [2.2](02-first-resource.md#22-prepare-your-aws-account) |
| `aws sts get-caller-identity` | Shows which account and user you are | [2.2](02-first-resource.md#22-prepare-your-aws-account) |
| `aws s3 ls` | Lists your buckets | [2.4](02-first-resource.md#24-init-plan-and-apply) |
| `aws eks update-kubeconfig --name tfcourse-dev --region us-east-1` | Connects kubectl to the cluster | [9.5](09-eks.md#95-connect-with-kubectl) |
| `aws sqs start-message-move-task --source-arn ARN` | Sends failed orders back to be tried again | [11.10](11-database-secrets-images.md#1110-handle-failed-orders) |
| `aws logs tail LOG_GROUP --since 1h` | Shows recent log lines | [12.6](12-domain-security-monitoring.md#126-see-what-is-happening) |
| `aws cloudfront create-invalidation --distribution-id ID --paths "/*"` | Clears the cache | [12.4](12-domain-security-monitoring.md#124-serve-users-faster) |

## Kubernetes

| Command | What it does | Lecture |
|---|---|---|
| `kubectl get nodes` | Lists the servers in the cluster | [9.5](09-eks.md#95-connect-with-kubectl) |
| `kubectl get pods -n store` | Lists the app's pods | [10.6](10-app-on-kubernetes.md#106-open-it-to-the-internet) |
| `kubectl get pods,service,ingress -n store` | Lists everything the app uses | [10.6](10-app-on-kubernetes.md#106-open-it-to-the-internet) |
| `kubectl describe pod POD_NAME -n store` | Shows why a pod doesn't start | [10.6](10-app-on-kubernetes.md#106-open-it-to-the-internet) |
| `kubectl logs -n store -l app=store-api` | Shows the order service's log | [11.5](11-database-secrets-images.md#115-connect-the-app-to-the-database) |
| `kubectl rollout status deployment/store -n store` | Waits for a new version | [10.6](10-app-on-kubernetes.md#106-open-it-to-the-internet) |
