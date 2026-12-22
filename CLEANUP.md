# Teardown and reset

Use this even after a partial apply. Stay in the original checkout with the original input file, account and backend. Renew the session first if needed. Run from the repository root. Before every deletion verify that each address belongs to this exercise. If state looks empty while resources exist, stop and locate the original backend. Never create fresh state over existing infrastructure.

1. Capture the current status with `bash scripts/status.sh`. In EC2 note the instance and root volume IDs privately. In VPC note the course VPC. In S3 note the exact bucket from `terraform -chdir=aws/state output -raw bucket` if created. Skip roots you never initialized.
2. Destroy the application first while the backend still exists.

```bash
terraform -chdir=aws/shop state list
terraform -chdir=aws/shop plan -destroy -out=remove.tfplan
terraform -chdir=aws/shop show remove.tfplan
terraform -chdir=aws/shop apply remove.tfplan
terraform -chdir=aws/shop state list
bash scripts/status.sh
```

3. Wait for termination and repeat the same check. Verify zero course counts, no live server and an empty state list. In EC2 verify the recorded disk is gone and the public address is released. Check the VPC page by ID. A terminated record may linger. If an interface blocks deletion, wait for termination and re-plan destruction. Resolve unexpected dependencies with the account owner.
4. If you migrated, retire the application backend only after confirming empty state. In aws/shop move backend.tf to backend.retired (ignored by Terraform), run `terraform init -migrate-state`, confirm the correct source and destination and check `terraform state list` again. Terraform can skip writing a local file for an already empty state. If it reports “No state file was found” after this step, verify successful backend initialization, the empty remote inventory from step 2 and zero live resources from step 3 before continuing. A missing file alone does not prove cleanup. Keep backend.retired private. If migration failed earlier, identify the authoritative state before proceeding. Never delete a bucket used by another checkout.
5. In S3 open the exact training bucket and turn on **Show versions**. Verify only dev/shop.tfstate and its lock history exist. Check no active run or remaining resource needs this history. Empty **only** this disposable course bucket using S3's Empty action and the exact name confirmation. This permanently deletes versions. If uncertain, preserve it. Refresh and verify no versions or delete markers remain. Do not use this exercise on shared backends.
6. Run `terraform -chdir=aws/state plan -destroy -out=remove.tfplan`. Review the four bucket resources, then run `terraform -chdir=aws/state apply remove.tfplan`. Confirm empty state with `terraform -chdir=aws/state state list` and refresh the same bucket search in S3. If BucketNotEmpty occurs, inspect versions and locks again. Check billing later for delayed usage.

For a clean start after successful teardown clone into a new directory and repeat setup. Keep earlier private files secure. Never push state backups. For a short practice pause, setting launch to false and applying a reviewed plan removes compute while keeping the network and any state storage. This is partial cleanup.
