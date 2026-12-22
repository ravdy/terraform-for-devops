# AWS lab setup · lectures 01–04

## Budget first

Use a dedicated learning account in **US East (N. Virginia), us-east-1**. Assume paid usage with no credits. Plan for approximately **USD 0.04 for two server hours**, plus small S3 requests, storage, any chargeable transfer and tax. This is an estimate, never a spending limit. Set a USD 1 [budget alert](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-create.html) before launch. Alerts can be delayed. Run [cleanup](CLEANUP.md) when leaving.

| Meter | Assumption | Two hours |
|---|---|---:|
| [EC2 Linux On-Demand](https://aws.amazon.com/ec2/instance-types/t3/) | One t3.micro, standard credits, $0.0104/hour | $0.0208 |
| [Public IPv4](https://aws.amazon.com/vpc/pricing/) | One address at $0.005/hour | $0.0100 |
| [EBS gp3](https://aws.amazon.com/ebs/pricing/) | 8 GB at $0.08/GB-month, 730-hour approximation | $0.0018 |
| [S3 Standard](https://aws.amazon.com/s3/pricing/) | Under 10 MB including versions, under 100 writes/list requests and 100 reads | Allow under $0.01 for this small lab |

The server and disk alone with its IP would total roughly $11.88 over 730 hours. No NAT gateway, paid endpoint, load balancer or domain is needed. Stop before an extended break and follow teardown. Stopped instances can retain billable disks. Recheck prices, account plan and region before each cohort. Optional hosted CI can consume GitHub Actions minutes. The local test script needs no cloud account.

## Prerequisites

Know how to edit text, use cd and read a URL. No prior Terraform required. Allow 4 GB RAM and 5 GB free disk. Use macOS or Linux with Bash, or Ubuntu via [WSL2](https://learn.microsoft.com/windows/wsl/install). Install Git, curl, Bash and Terraform using [the installation steps](LOCAL-SETUP.md#prepare-once), steps 1–2 only. Choose Terraform 1.15.2 for parity, supported configuration range 1.10 to below 2. Install [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) with the official package for your CPU. On macOS run the downloaded package, on Linux unpack the official installer and run sudo ./aws/install. Verify with these commands.

```bash
git --version
curl --version
terraform version
aws --version
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
git switch -c practice
bash scripts/aws-check.sh
```

Expect four passing plan tests. They download the AWS provider and use mock responses. If installation fails, check architecture, disk, proxy and registry access. Keep the committed provider lock files.

## Access and identity

Use a dedicated sandbox account with MFA, one learner per account. Ask the account owner for a temporary role or permission set. Never use a root session, production credentials or hard-coded keys. Use [IAM Identity Center](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sso.html) with the supplied start URL, SSO region, sandbox account and role. If your lab issues a temporary named profile, use its name and skip SSO configuration and login.

Ask the administrator to scope these capabilities to the disposable sandbox. This list describes capabilities, not a deployable IAM policy.

- STS identity check, SSM GetParameter for the public Amazon Linux parameter, EC2 Describe and tag operations. Create, modify, associate and delete course VPCs, subnets, gateways, routes, tables, security groups and rules. Launch, tag, inspect and terminate instances including their network interfaces and encrypted root volumes. Use the account's default EBS key.
- Create and inspect the dedicated S3 bucket, tag it, manage public access blocks, encryption and versioning, list versions, read/write state, create/read/delete lock objects and remove versions and the empty bucket at teardown. See [backend permissions](https://developer.hashicorp.com/terraform/language/backend/s3#permissions-required). No IAM role creation, SSH key pair or instance profile required.
- Budget access or an administrator-created alert. Check the account permits t3.micro, regional public IPv4 addresses and a new VPC. For AccessDenied capture the denied action privately and ask the owner for that capability only.

```bash
aws configure sso --profile course
export AWS_PROFILE=course AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
aws sso login --profile course
read -r -s TF_VAR_account_id
export TF_VAR_account_id
bash scripts/prepare.sh
```

At read, type the expected 12-digit sandbox ID privately and press Enter. Repeat exports, read and login in a new shell. Clear conflicting AWS credential environment variables first. The script verifies identity, gets the current public IPv4 from AWS and resolves an Amazon Linux 2023 AMI using SSM. It writes an ignored aws/shop/terraform.tfvars with compute off. It refuses to overwrite existing inputs. Preserve the file until teardown. If the network changes, update only viewer to your new public IPv4 followed by /32. Never widen access. The page carries only dummy text over HTTP. Use HTTPS for real workloads.

Run `bash scripts/status.sh` from the root. Expect zero counts and an empty array in a fresh sandbox. If anything exists, identify the other lab before proceeding. The script filters by course tag and cannot establish an empty AWS account. Use the same account and checkout throughout. No plans, state, screenshots containing identifiers or generated inputs belong in Git.
