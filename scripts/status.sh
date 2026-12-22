#!/usr/bin/env bash
set -euo pipefail
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
: "${AWS_PROFILE:?Set your sandbox profile}"
: "${TF_VAR_account_id:?Set your expected account}"
test "$(aws sts get-caller-identity --query Account --output text)" = "$TF_VAR_account_id" || { echo "Wrong account"; exit 1; }
echo "Matched sandbox | us-east-1 | Project=TerraformCourse"
filter=Name=tag:Project,Values=TerraformCourse
for entry in vpcs:Vpcs subnets:Subnets internet-gateways:InternetGateways route-tables:RouteTables security-groups:SecurityGroups security-group-rules:SecurityGroupRules; do
 printf '%s ' "${entry%:*}"
 aws ec2 "describe-${entry%:*}" --filters "$filter" --query "length(${entry#*:})" --output json
done
echo "Non-terminated instances (name, state, type)"
aws ec2 describe-instances --filters "$filter" Name=instance-state-name,Values=pending,running,stopping,stopped,shutting-down --query 'Reservations[].Instances[].[Tags[?Key==`Name`].Value|[0],State.Name,InstanceType]' --output json
