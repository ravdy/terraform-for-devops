# Live AWS rehearsal · 23 December 2026 IST

Run in us-east-1 from an isolated export of the Terraform course. Terraform 1.15.2, AWS provider 6.75.0, AWS CLI 2.34.45, macOS 26.3 Apple Silicon. Local initialization used the downloaded provider mirror. The commands below summarize observed checks without account IDs, addresses or raw state.

| Exercise | Before | Action and observed result |
|---|---|---|
| Account and inventory | One existing VPC, no matching course resources, no training state buckets | Matched the authorized profile via STS. Prepared a /32 viewer and the AL2023 image via SSM. Compute initially disabled. |
| Network | Zero tagged VPCs, subnets, gateways, route tables, groups and rules | Nine managed objects added. One VPC, two available /24 subnets in us-east-1a and us-east-1b, one gateway, one route table with two associations, one security group and one rule. Follow-up plan clean. |
| Validation | Allowed individual viewer | A plan with 0.0.0.0/0 was rejected. AWS reported one TCP 80 rule for the configured viewer. |
| EC2 | URL disabled and no course server | One t3.micro added with required metadata tokens, encrypted 8 GB gp3 disk and deletion on termination. The page returned shop-dev and release 1. Both EC2 status checks reached OK. |
| Drift | Name shop-dev | Set shop-manual through EC2. The refresh-only plan showed the external edit. The normal plan repaired exactly one resource in place. The same instance served release 1. |
| Address move | Rule labelled viewer | Changed the address to browser using a moved block. No AWS additions, changes or deletions. The rule ID stayed the same. The module reported two subnets. |
| Import | No matching unmanaged VPC | Created a distinct 10.93.0.0/16 VPC, imported its ID, verified no changes, destroyed exactly one VPC and confirmed zero matches by ID. |
| Release | Browser equivalent HTTP GET returned release 1 | One EC2 replacement. HTTP GET returned release 2, the VPC ID was unchanged, the previous instance terminated and its disk was absent. Follow-up plan clean. |
| Rollback | HTTP GET returned release 2 | One replacement restored release 1. Both status checks reached OK. The VPC stayed unchanged. The release 2 instance terminated and its disk was absent. Follow-up plan clean. |
| S3 | No training bucket | Four Terraform resources added. Verified enabled versioning, all four public access blocks, AES256 encryption and no prior versions. Waited at least 15 minutes before migrating. |
| Backend migration | Ten managed objects plus the availability zone data source in local state | Same address list and same EC2 ID after migration. S3 returned an AES256-encrypted state object and the plan was clean. |
| Locking | No active .tflock | Pending approval created the lock. A second plan timed out with a state lock error. Declining the first run released the lock. A fresh plan showed no changes. |

## Test evidence and scope

- The [hosted Terraform AWS checks](https://github.com/ravdy/terraform-for-devops/actions/runs/51140001961) passed on e617c41. Four mock plan tests passed locally. Deliberately expecting three subnets caused an assertion failure. Restoring two returned all checks to green.
- The optional release variable exercise passed mock checks for release 2 and rejection of release 3. The original local practice track passed its separate check script.
- Fixed paginated rule counts, generated tfvars formatting and a test that inherited launch=true from the active learner directory. Retested the hosted workflow and local tests.
- To use the S3 propagation window, the bucket was provisioned early. Drift, the address move and both release changes ran before migration. A real remote lock and clean plans were tested after migration. Run the exact recording sequence during final rehearsal.
- AWS CLI and Terraform verified the resources. HTTP requests verified the page. This run did not test console navigation, SSO onboarding, budget configuration, video playback or Windows. No account-wide billing settings were changed. Check actual costs after usage posts.

## Cleanup verified

| Scope | Before cleanup | Final AWS observation |
|---|---|---|
| Network and compute | Ten managed objects | All ten destroyed. Zero tagged VPCs, subnets, gateways, route tables, security groups, rules and non-terminated servers. |
| EC2 storage and networking | Three instance IDs recorded across both replacements and final teardown | All three terminated, zero matching EBS volumes and zero interfaces in the removed VPC. |
| VPC baseline | One VPC before the course run | One VPC after cleanup. Neither of the two VPC IDs created for training remained. |
| State | Private versioned S3 backend | Remote state contained zero bindings. Confirmed no live lock and removed 15 training versions and delete markers. Destroyed all four backend resources. Zero matching training buckets remained. |

When reverting to local state after destroying the application, Terraform reported no local state file. The successful backend change, empty remote resource list and independent AWS inventory confirmed teardown. See [cleanup guidance](CLEANUP.md).
