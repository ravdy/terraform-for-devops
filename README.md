# Terraform for DevOps on AWS · 2027

Deploy a small storefront in a real AWS account. Start with an empty network, serve a page to your own browser, move Terraform state into private S3 storage, repair an incident and remove the entire environment. The final challenge is to release a new version and prove you can roll it back.

**38 lectures · 9 modules · 5 hours 2 minutes of demonstrations · beginner to advanced practice**. Allow two half days with exercises. Budget about **USD 0.04 for two running hours** under the [pricing assumptions](SETUP.md). AWS usage is billable. Use [teardown](CLEANUP.md) before leaving. Only the preflight tests and CI use mocked responses.

[Setup](SETUP.md) · [Recording guide](QA.md) · [Network and server](aws/shop) · [State bucket](aws/state) · [Challenges and answers](aws/answers/release.md) · [Optional local track](LOCAL.md)

## How to use every practical lecture

Each numbered row is one lecture. Times are demonstration estimates. Use the module's directory, audience and links for every row. Keep a second terminal at the repository root with the same login and exports. **Status** means run `bash scripts/status.sh` in that terminal and refresh the same AWS console view. **Inventory** means `terraform state list` in the active root. Before first apply, a missing state is expected. Confirm it is a new deployment before continuing.

**Deploy** means run the following commands individually. Capture Status and Inventory first. Read the plan aloud, pause for a prediction and stop on unexpected changes. Applying a saved plan needs no additional prompt. Afterward repeat Status and Inventory, verify the service itself, then check for a clean plan. Use this procedure every time the word Deploy appears.

```bash
terraform fmt -check -recursive
terraform validate
terraform plan -out=review.tfplan
terraform show review.tfplan
# Pause here and approve only the changes you understand.
terraform apply review.tfplan
terraform state list
terraform plan
```

## 1 · Meet the project and prepare AWS

Beginner · repository root · [Setup steps and access](SETUP.md)

| Lecture | Demonstration and learner exercise |
|---|---|
| 01 · Welcome and outcome · 3 min | Show a working sample page and trace browser → internet gateway → subnet → EC2. Show S3 on a separate management path. Ask which component remembers the instance ID. |
| 02 · Tools and expected cost · 9 min | Check current versions. Follow setup to install the CLI tools and clone the repo. Repeat version checks. Calculate the approximate cost of leaving the server overnight. |
| 03 · Sandbox and billing · 8 min | Check the current AWS region and existing budgets. Select N. Virginia, configure an alert and refresh the budget list. Explain why an alert cannot stop an instance. |
| 04 · Authenticate safely · 8 min | Compare the unsigned or expired profile with a successful sandbox identity check. Follow the login and prepare commands. Mask private values. Inspect the generated inputs and confirm launch is false. |
| 05 · Establish the baseline · 6 min | Run Status, open VPC and EC2 in the same region and note existing resources. Run the four mock checks. Repeat Status to demonstrate the tests created nothing. |

**Check** — Where is the instance ID recorded? Terraform state binds the address to AWS's ID. If identity verification fails, review the profile and expected account before changing anything.


## 2 · First real AWS network

Beginner · run `cd aws/shop` from root · [Starter](aws/shop/main.tf) · [Network](aws/shop/modules/network/main.tf)

| Lecture | Demonstration and learner exercise |
|---|---|
| 06 · Read a resource · 7 min | Open the network module. Identify aws_vpc.shop, its CIDR and Name tag. Compare the declared name with today's empty VPC search. Explain that configuration describes a desired result. |
| 07 · Initialize and validate · 7 min | Compare the folder before and after terraform init. Run terraform providers and terraform validate. Distinguish the downloaded plugin from the committed lock file. |

*Optional feedback after L07* — If you have a moment, please leave an honest review. What made sense so far, and what could be clearer?

| Lecture | Demonstration and learner exercise |
|---|---|
| 08 · Read the first plan · 9 min | Capture Status. Run terraform plan and count the VPC, two subnets, gateway, route table, two associations, group and rule. Repeat Status. Explain why nine proposed additions have created nothing. |
| 09 · Build and verify · 10 min | Deploy with launch false. Compare the same VPC search, subnet list and security group with the baseline. Find the nine managed addresses plus any data source. Verify zero servers and a second plan with no changes. |

**Check** — Why did init create no VPC? It installed dependencies. If a server is planned, check the private input file and command-line overrides.


## 3 · Make the network understandable

Beginner to intermediate · stay in aws/shop · [Terraform expressions](https://developer.hashicorp.com/terraform/language/expressions)

| Lecture | Demonstration and learner exercise |
|---|---|
| 10 · Variables and validation · 7 min | Compare Status before and after `terraform plan -var=viewer=0.0.0.0/0`. Explain the /32 guard and read the validation failure. Restore a normal plan. |
| 11 · Data sources and locals · 8 min | Run terraform console. Inspect local.zones, then keys(local.zones). Exit with exit. Trace the two available zones to stable keys. Predict the consequence of changing a key. |
| 12 · Subnets and loops · 8 min | In the console evaluate `cidrsubnet("10.42.0.0/16",8,1)`. Compare 10.42.1.0/24 with the first subnet in AWS. Explain why for_each names subnets while count toggles one server. |
| 13 · Routes and ingress · 9 min | In VPC follow both subnet associations to the default route and internet gateway. Compare the route destination with the single allowed inbound client. Trace the group ID reference in code. |

**Check** — Does a default route allow every visitor? No. The security group separately limits inbound TCP 80. If zones are missing, verify region and DescribeAvailabilityZones access.

## 4 · Launch a real storefront

Intermediate · aws/shop · [Startup script](aws/shop/start.sh.tftpl) · billable EC2, disk and IPv4 start here

| Lecture | Demonstration and learner exercise |
|---|---|
| 14 · Choose the image and disk · 7 min | Compare the prepared AMI with the Amazon Linux 2023 public parameter in Setup. Find the encrypted 8 GB root disk, standard CPU credits and required metadata tokens. Explain why pinning the AMI avoids surprise replacements. |
| 15 · Bootstrap the application · 8 min | Read start.sh.tftpl. Trace the name into the HTML and the systemd service. Run bash -n start.sh.tftpl. Explain why the included Python runtime avoids a package download. |
| 16 · Provision EC2 · 10 min | Record zero servers and `terraform output -raw url` showing disabled. Set launch to true in terraform.tfvars. Deploy. Expect one new server. Refresh EC2 until running and check both status checks. |
| 17 · Verify from a browser · 7 min | Run `curl -fsS --max-time 10 "$(terraform output -raw url)"`. Open the same HTTP URL in a browser. Expect shop-dev and release 1. Compare a running server with a responding application. |

**Check** — Why might EC2 be running before the page appears? Startup may still be executing. Retry after a minute, then check viewer IP, route, public IP and HTTP scheme. Never open SSH or widen ingress to troubleshoot.

## 5 · Share state safely in S3

Intermediate · [Bucket root](aws/state) and [backend starter](aws/shop/backend.example) · [S3 guidance](https://developer.hashicorp.com/terraform/language/backend/s3) · small storage and request charges

| Lecture | Demonstration and learner exercise |
|---|---|
| 18 · Locate local state · 7 min | In aws/shop run Inventory. Record the VPC and instance IDs privately for comparison. Show the local state filename without opening its contents. Explain why Git cannot coordinate concurrent Terraform writes. |
| 19 · Bootstrap private storage · 10 min | Run `cd ../state` and terraform init. Search S3 for tf-shop-state- before deploying. Deploy the four bucket resources. Confirm versioning, AES256 encryption and all public access blocks on the exact output bucket. Keep this root's state local and protected. |
| 20 · Plan the migration · 7 min | Inspect the empty bucket and backend.example. Identify the state key and use_lockfile setting. Wait at least 15 minutes after first enabling versioning before writing objects. Use the interval for the review exercise below. |
| 21 · Migrate and verify · 10 min | Follow the commands below in order. Check the source and destination privately before confirming the copy. Refresh S3. Compare the same resource IDs and the clean plan. |
| 22 · Observe locking · 8 min | In aws/shop run terraform apply without a saved plan after temporarily changing name to shop-demo. Pause at approval. Observe the .tflock object and run terraform plan -lock-timeout=5s in a second logged-in shell in the same directory. Decline the apply, restore shop-dev and recheck the lock and plan. |

During the wait, identify who may read state and who may remove a lock. Review [backend permissions](https://developer.hashicorp.com/terraform/language/backend/s3#permissions-required). The state bucket must outlive the resources it tracks.

```bash
# Start L21 from aws/state
bucket=$(terraform output -raw bucket)
cd ../shop
cp backend.example backend.tf
terraform init -migrate-state -backend-config="bucket=$bucket" -backend-config="allowed_account_ids=[\"$TF_VAR_account_id\"]"
terraform state list
terraform plan
```

**Check** — Does a lock protect two different state keys managing one VPC? No. Keep one owner. If migration shows unexpected creates, stop and verify the bucket, key, account and state history. Never force-unlock an active run.

## 6 · Diagnose and recover

Intermediate · aws/shop · [State commands](https://developer.hashicorp.com/terraform/cli/state) · [Refactoring](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring)

| Lecture | Demonstration and learner exercise |
|---|---|
| 23 · Simulate drift · 7 min | Record the instance Name and ID. In EC2 change only this lab instance's Name tag to shop-manual. Refresh and confirm the new tag. Compare terraform plan -refresh-only with terraform plan. |
| 24 · Restore the declared tag · 7 min | Deploy only if the plan repairs the tag in place. Confirm shop-dev is back, the ID is unchanged and the page still responds. Discuss when the code should change instead. |
| 25 · Rename an address · 10 min | In the root rename the ingress resource label viewer to browser, update the test references and add the move below. Compare the proposed move with the original Inventory. Deploy only with zero remote additions or deletions. Confirm the new address and unchanged rule ID. |
| 26 · Adopt an existing VPC · 9 min | Use the [isolated import exercise](aws/import/README.md). Show the unmanaged VPC in AWS, import it into a separate root, and compare its ID before and after. |

```hcl
moved {
  from = aws_vpc_security_group_ingress_rule.viewer
  to   = aws_vpc_security_group_ingress_rule.browser
}
```

**Check** — When is import appropriate? For an existing unmanaged object. A previously bound object needs a move. If a rename proposes deletion, verify both addresses and the selected state before applying.

## 7 · Build a reusable module and test it

Intermediate · aws/shop and repository root · [Testing](https://developer.hashicorp.com/terraform/language/tests)

| Lecture | Demonstration and learner exercise |
|---|---|
| 27 · Map the module interface · 8 min | Trace name and zones into modules/network. Compare module.network.subnets in terraform console with both AWS subnet IDs. Explain how the caller uses outputs without knowing child resource labels. |
| 28 · Extend the module · 8 min | Add `output "subnet_count" { value = length(aws_subnet.public) }` in the child. Run terraform fmt -recursive and terraform validate. Compare module.network.subnet_count in the console with the two AWS subnets. No infrastructure change is required. |
| 29 · Write a failing test · 8 min | From root run bash scripts/aws-check.sh. Temporarily change the expected subnet count to three in shop.tftest.hcl and rerun. Read the failure and check Status. |
| 30 · Restore the contract · 7 min | Restore the expected count to two and rerun the four checks. Verify unchanged AWS resources. Explain why mocked tests cannot establish live network connectivity. |

**Check** — Which evidence proves access? A successful HTTP response from the allowed client. If tests cannot find the renamed rule, update the test references from L25.

## 8 · Review changes as a team

Applied intermediate · repository root · [CI workflow](.github/workflows/terraform.yml) · [Review worksheet](REVIEW.md)

| Lecture | Demonstration and learner exercise |
|---|---|
| 31 · Protect credentials and state · 6 min | Run git status --short and git check-ignore aws/shop/terraform.tfvars aws/shop/backend.tf aws/shop/review.tfplan. Confirm all three are ignored. Explain why .terraform.lock.hcl belongs in Git. |
| 32 · Run a CI check · 8 min | Compare git diff with the module ticket. Run bash scripts/aws-check.sh locally. Optionally fork the repository and run Terraform AWS checks from Actions → Run workflow. Compare job results. No AWS credentials belong in this test job. |
| 33 · Design deployment approval · 8 min | Complete REVIEW.md for the next release. Identify trusted revision, state key, owner and replacement impact. Sketch GitHub OIDC with a repository and environment restricted role. Keep production deployment outside this lab. |

**Check** — Should a merged revision reuse an earlier plan? Regenerate and approve the plan for the intended commit. If Actions is disabled, use the identical local script.

## 9 · Capstone — release, rollback and retire

Independent practice · aws/shop · [Solution](aws/answers/release.md) · [Teardown](CLEANUP.md)

| Lecture | Demonstration and learner exercise |
|---|---|
| 34 · Take the release ticket · 6 min | Capture current URL, response, server ID, VPC and two subnets. Write a ticket to publish release 2 without changing the network. Predict downtime and record rollback criteria. |
| 35 · Deliver release 2 · 12 min | Edit the heading in the startup template. Run the checks and Deploy. Expect only the server to be replaced. Refresh the URL from outputs and verify release 2. Compare the network IDs. |
| 36 · Roll back · 10 min | Restore release 1 in the template, review the replacement and Deploy. Confirm the restored page, stable VPC and clean plan. Explain why this single-host approach causes downtime. |
| 37 · Remove the environment · 12 min | Follow CLEANUP.md. Compare Status, Inventory, EC2 volumes, VPC and S3 before and after. Record any delayed deletion and repeat the check. |
| 38 · Congratulations and next steps · 3 min | Show the release evidence and empty inventory. Explain how to reuse the module with an independently owned staging state. Identify what HTTPS and a load balancer would add before serving real customers. |

**Pass criteria** — Show both release versions and rollback, unchanged network IDs, passing tests, verified remote state and release of compute, storage and networking. A missing check needs a repeat demonstration.
