# L25 · Import only a new disposable VPC

Optional, no server or public IP. Use your existing training login and a separate directory, aws/import. Confirm VPC quota first. If you already see a VPC called course-import-only, stop. Do not use the storefront VPC or a default VPC.

1. Initialize with `terraform init`. Show the empty or absent state and the VPC console in us-east-1 with the Name filter course-import-only.
2. In VPC select Create VPC → VPC only. Enter course-import-only and IPv4 CIDR 10.93.0.0/16, no IPv6 and default tenancy. Create it. Verify exactly one matching VPC and copy its ID privately. Confirm Terraform has no binding yet.
3. Run `read -r VPC_ID`, paste only that new ID and press Enter. Run `terraform import aws_vpc.adopted "$VPC_ID"`. Compare `terraform state list` and the same console search. One binding should appear with no second VPC. Run `terraform plan`. Investigate any differences instead of applying them automatically.
4. Check the ID in `terraform state show aws_vpc.adopted` privately. Run `terraform plan -destroy` and `terraform destroy` only when the one disposable VPC is the sole deletion. Refresh the same filter and show the empty state. If import failed before binding, delete only the newly created empty VPC in the console after confirming its ID. Return to aws/shop.

An address already in state is a reason to stop and inspect ownership. [Import reference](https://developer.hashicorp.com/terraform/cli/commands/import)
