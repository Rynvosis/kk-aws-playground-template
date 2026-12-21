#!/usr/bin/env bash
# Usage: ./scripts/deploy.sh [stack ...]   (no args = every stack, in number order)
set -euo pipefail
[[ "${KK_PLAYGROUND:-}" == "1" ]] || { echo "Run this inside ./session.sh" >&2; exit 1; }
cd "$(dirname "$0")/.."

if (( $# )); then
  stacks=$(printf "stacks/%s/\n" "$@" | sort)
else
  stacks=$(printf "%s\n" stacks/*/ | sort)
fi

for stack in ${stacks}; do
  [[ -d "${stack}" ]] || { echo "No such stack: ${stack}" >&2; exit 1; }
  echo "== Deploying ${stack}"
  if grep -q 'backend "s3"' "${stack}"*.tf; then
    [[ -f backend.hcl ]] || { echo "No backend.hcl: deploy 00-remote-state first." >&2; exit 1; }
    terraform -chdir="${stack}" init -input=false -reconfigure -backend-config=../../backend.hcl
  else
    terraform -chdir="${stack}" init -input=false
  fi
  terraform -chdir="${stack}" apply -auto-approve -input=false
done
