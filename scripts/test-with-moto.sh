#!/usr/bin/env bash
# Offline test: runs a REAL `terraform apply` against "moto", an open-source mock of the AWS API, then checks the result
# and destroys it. No AWS account, no credentials, no cost. It proves the code is valid and the resources fit together;
# it does NOT prove real AWS behaviour (instances, health checks, networking). See the README.
#
# Needs: terraform, docker, python3, ssh-keygen, curl.   Run from the repo root:  bash scripts/test-with-moto.sh
set -uo pipefail
cd "$(dirname "$0")/.."
export AWS_ENDPOINT_URL=http://localhost:5000 AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_REGION=us-east-1
pass=0; fail=0
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then echo "PASS  $d"; pass=$((pass+1)); else echo "FAIL  $d"; fail=$((fail+1)); fi; }

rm -f terraform.tfstate terraform.tfstate.backup
docker rm -f moto-tf-test >/dev/null 2>&1
docker run -d --name moto-tf-test -p 5000:5000 motoserver/moto:latest >/dev/null || { echo "could not start moto"; exit 1; }
trap 'docker rm -f moto-tf-test >/dev/null 2>&1; rm -f terraform.tfstate terraform.tfstate.backup' EXIT
for i in $(seq 1 30); do curl -s localhost:5000/moto-api/data.json >/dev/null 2>&1 && break; sleep 1; done

KEYDIR=$(mktemp -d); ssh-keygen -q -t ed25519 -N "" -f "$KEYDIR/k" -C "moto-test"
VARS=(-var admin_cidr=203.0.113.10/32 -var "ssh_public_key=$(cat "$KEYDIR/k.pub")" -var enable_session_manager=false -var asg_wait_for_capacity=0)

check "terraform fmt is clean"            terraform fmt -recursive -check
check "terraform init"                    terraform init -backend=false -input=false
check "terraform validate"                terraform validate
check "terraform apply (against moto)"    terraform apply -auto-approve -input=false "${VARS[@]}"
check "state has 40+ resources"           bash -c "test \$(terraform state list | wc -l) -ge 40"
check "output: ALB DNS name exists"       bash -c "terraform output -raw alb_dns_name | grep -q amazonaws.com || terraform output -raw alb_dns_name | grep -q ."
check "output: bastion has a public IP"   bash -c "terraform output -raw bastion_public_ip | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'"
count_ids() { terraform output -json "$1" | python3 -c 'import sys, json; print(len(json.load(sys.stdin)))'; }
subnets_ok() { test "$(count_ids public_subnet_ids)" -eq 2 && test "$(count_ids private_subnet_ids)" -eq 2; }
# After a successful apply a second plan must not ADD or DESTROY anything. (It may still list a few in-place updates:
# the mock drops rule descriptions, tags and some defaults, so only a plan against real AWS can prove "no changes at all".)
plan_adds_nothing() { terraform plan -input=false -no-color "${VARS[@]}" | grep -Eq "(No changes|Plan: 0 to add, [0-9]+ to change, 0 to destroy)"; }
check "2 public + 2 private subnets"      subnets_ok
check "second plan adds and destroys nothing"       plan_adds_nothing
check "terraform destroy"                 terraform destroy -auto-approve -input=false "${VARS[@]}"
check "state is empty after destroy"      bash -c "test \$(terraform state list | wc -l) -eq 0"
rm -rf "$KEYDIR"
echo; echo "Result: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
