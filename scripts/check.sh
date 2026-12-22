#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
echo "Isolated copy $tmp"
git archive HEAD labs solutions | tar -x -C "$tmp"
cd "$tmp"
terraform fmt -check -recursive
for path in labs/* solutions/*; do (
 echo "Checking $path"
 cd "$path"
 terraform init -lockfile=readonly -input=false >/dev/null
 terraform validate
 case "$path" in
 labs/07*|labs/08*)
   if terraform test -no-color >result 2>&1; then exit 1; fi
   grep 'Test assertion failed' result
   ;;
 */06*|solutions/07*|solutions/08*) terraform test ;;
 esac
 case "$path" in */07*) exit 0;; esac
 set --
 case "$path" in
 */03*) set -- -var-file=qa.tfvars
 if terraform plan -var=stage=prod -no-color >result 2>&1; then exit 1; fi
 grep 'Choose dev or qa' result;;
 esac
 terraform plan "$@" -out=review.tfplan >/dev/null
 terraform apply review.tfplan >/dev/null
 case "$path" in
 labs/05*) echo drift > generated/index.html
 if terraform plan -detailed-exitcode >/dev/null; then exit 1; else test "$?" = 2; fi
 terraform apply -auto-approve >/dev/null
 cp ../../solutions/05-state/main.tf .
 terraform plan -out=move.tfplan -no-color | grep 'has moved'
 terraform apply move.tfplan >/dev/null
 terraform state list | grep local_file.home;;
 solutions/08*) grep '"port":9090' generated/qa-worker.json;;
 esac
 terraform plan "$@" -detailed-exitcode >/dev/null
 terraform destroy "$@" -auto-approve >/dev/null
 test -z "$(terraform state list)"
); done
echo 'All checks passed'
