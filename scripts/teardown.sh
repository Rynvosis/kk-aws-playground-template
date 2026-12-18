#!/usr/bin/env bash
set -euo pipefail
[[ "${KK_PLAYGROUND:-}" == "1" ]] || { echo "Run this inside ./session.sh" >&2; exit 1; }
cd "$(dirname "$0")/.."
for stack in $(printf "%s\n" stacks/*/ | sort -r); do
  echo "== Destroying ${stack}"
  terraform -chdir="${stack}" destroy -auto-approve
done
