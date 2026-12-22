#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
: "${AWS_PROFILE:?Set your sandbox profile}"
: "${TF_VAR_account_id:?Export the expected sandbox account ID}"
[[ "$TF_VAR_account_id" =~ ^[0-9]{12}$ ]]
test "$(aws sts get-caller-identity --query Account --output text)" = "$TF_VAR_account_id" || { echo "Wrong account"; exit 1; }
file=aws/shop/terraform.tfvars
if test -e "$file"; then echo "Keeping existing inputs. Review privately."; exit 1; fi
ip=$(curl -4fsS https://checkip.amazonaws.com)
[[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]
ami=$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
[[ "$ami" =~ ^ami-[0-9a-f]+$ ]]
umask 077
set -C
printf 'viewer = "%s/32"\nami    = "%s"\nlaunch = false\nname   = "shop-dev"\n' "$ip" "$ami" > "$file"
echo "Account matched. Inputs prepared for us-east-1. Compute disabled."
