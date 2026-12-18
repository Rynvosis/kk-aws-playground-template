#!/usr/bin/env bash
set -euo pipefail
[[ "${KK_PLAYGROUND:-}" == "1" ]] || { echo "Run this inside ./session.sh" >&2; exit 1; }
cd "$(dirname "$0")/.."
for stack in $(printf "%s\n" stacks/*/ | sort); do
  echo "== Deploying ${stack}"
  if grep -q 'backend "s3"' "${stack}"*.tf; then
    [[ -f backend.hcl ]] || { echo "No backend.hcl: deploy 00-remote-state first." >&2; exit 1; }
    terraform -chdir="${stack}" init -input=false -reconfigure -backend-config=../../backend.hcl
  else
    terraform -chdir="${stack}" init -input=false
  fi
  terraform -chdir="${stack}" apply -auto-approve -input=false
done
