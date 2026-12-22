# L01 · Your first working directory

**Expected mandatory and optional service cost — USD 0.** Use your own computer and internet connection. The course creates local files and runs a simulated AWS test. No AWS, paid Terraform service, Docker, credit card or login required. The public clone works without GitHub sign-in. Use a free GitHub account only if you want your own fork. Never use a company infrastructure checkout for these drills.

You should be able to edit text, open a terminal and change folders. No coding or cloud experience assumed. A port is a numbered network endpoint. A CIDR describes a range of IP addresses. We revisit both in M7.

## Prepare once

Allow 4 GB RAM and 5 GB free disk as a planning allowance, especially for the AWS plugin. Use a current 64-bit macOS or Linux machine, or Ubuntu in [Windows WSL2](https://learn.microsoft.com/windows/wsl/install). Keep WSL files in your Linux home directory. Use Bash or Zsh and any text editor. Internet access to GitHub, the Terraform registry and HashiCorp releases is needed for downloads.

1. Install Git 2.25+ and Bash 3.2+. On macOS run `xcode-select --install` for Git if needed. On Ubuntu run `sudo apt update && sudo apt install git bash unzip`.
2. Use the [Terraform CLI installer](https://developer.hashicorp.com/terraform/install). Choose the binary for your OS and CPU, verify the published checksum and unpack it. For a reproducible course use [1.15.2](https://releases.hashicorp.com/terraform/1.15.2/). The configuration accepts 1.10 through 1.x. From the unpacked directory run

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 terraform "$HOME/.local/bin/terraform"
export PATH="$HOME/.local/bin:$PATH"
git --version
bash --version
terraform version
```

Save that export in ~/.zshrc or ~/.bashrc for future terminals. Use `command -v terraform` if the version differs.

3. Clone the repository. If contributing, fork first and substitute your own clone URL.

```bash
git clone https://github.com/ravdy/terraform-for-devops.git
cd terraform-for-devops
git switch -c practice
terraform -chdir=labs/02-release init
terraform -chdir=labs/02-release validate
```

Look for successful initialization and valid configuration. The first download may take time. If blocked, check network access and system clock. Keep provider checksum verification enabled. If a lock file differs from Git, start in a fresh clone. The AWS provider is larger and only needed in M7. The repository includes module code, fixture values, dependency locks, test cases and worked answers.

## Finish or reset

Run `terraform destroy` from the exact local lab you used, inspect the proposed deletions and type `yes`. In M3 use `terraform destroy -var-file=qa.tfvars`. Confirm `terraform state list` is empty. M7 only uses a mock test, so skip destroy there. Do not remove state to fix an error. Keep the original directory until cleanup succeeds.

To start again, return to the parent of the repository and repeat the clone command with a new destination such as `terraform-for-devops-retry` at the end. This preserves your earlier work. For a single lesson, compare main.tf with the matching solution after attempting the challenge. State, plans and generated files are private to each directory. Never commit them or real secrets.
