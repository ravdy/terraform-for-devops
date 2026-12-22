#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
echo "Test copy $work"
for d in state shop; do
 mkdir "$work/$d"
 cp aws/"$d"/{main,versions}.tf aws/"$d"/.terraform.lock.hcl aws/"$d"/*.tftest.hcl "$work/$d/"
 if [ "$d" = shop ]; then
  cp aws/shop/*.tftpl "$work/shop/"
  cp -R aws/shop/modules "$work/shop/"
  bash -n "$work/shop/start.sh.tftpl"
 fi
 (
 cd "$work/$d"
 terraform fmt -check -recursive
 terraform init -backend=false -lockfile=readonly -input=false
 terraform validate
 terraform test -no-color
 )
done
mkdir "$work/import"
cp aws/import/{main,versions}.tf aws/import/.terraform.lock.hcl "$work/import/"
cd "$work/import"
terraform fmt -check
terraform init -backend=false -lockfile=readonly -input=false
terraform validate
