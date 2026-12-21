#!/usr/bin/env bash
# Usage: ./session.sh [region]
# Sandboxed shell with KodeKloud Playground credentials only.
# In the shell: 'kk-renew' swaps in new credentials, 'exit' leaves (credentials stay
# cached until the session expires, so ./session.sh reopens it or opens a second shell).
set -euo pipefail

REGION="${1:-us-east-1}"
HOURS="${KK_SESSION_HOURS:-3}"
ALLOWED_REGIONS="us-east-1 us-east-2 us-west-2"
RENEW_CODE=99
END_CODE=97
REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"

[[ " ${ALLOWED_REGIONS} " == *" ${REGION} "* ]] || { echo "Region must be one of: ${ALLOWED_REGIONS}" >&2; exit 1; }
for cmd in aws terraform; do
  command -v "$cmd" >/dev/null || { echo "Missing '$cmd'. Install it first (macOS: brew install ${cmd/aws/awscli})." >&2; exit 1; }
done

SANDBOX_DIR="$(mktemp -d)"
trap 'rm -rf "${SANDBOX_DIR}"' EXIT

# Credentials are cached (owner-only file) until the session ends, so you can
# reopen the shell or run a second terminal without pasting them again.
CACHE_DIR="${XDG_CACHE_HOME:-${HOME}/.cache}/kk-playground"
CACHE_FILE="${CACHE_DIR}/session"
# Only delete the cache if it still holds this shell's key: another terminal
# may already have renewed it with newer credentials.
clear_cache() {
  [[ -f "${CACHE_FILE}" ]] || return 0
  grep -qxF "KEY_ID=$(printf '%q' "${KEY_ID:-}")" "${CACHE_FILE}" || return 1
  rm -f "${CACHE_FILE}"
}

CLEAN_ENV=()
for v in $(env | grep -o '^AWS_[A-Z_]*' || true); do CLEAN_ENV+=("-u" "$v"); done

load_cache() {
  [[ -f "${CACHE_FILE}" ]] || return 1
  # shellcheck source=/dev/null
  source "${CACHE_FILE}"
  local left=$(( END_EPOCH - $(date +%s) )) answer
  if (( left <= 0 )); then clear_cache || true; return 1; fi
  read -rp "Active credentials found for account ${ACCOUNT} ($(( left / 3600 ))h$(( left % 3600 / 60 ))m left). Continue? [Y/n] " answer
  [[ "${answer}" =~ ^[Nn] ]] && return 1
  return 0
}

save_cache() {
  ( umask 077; mkdir -p "${CACHE_DIR}"
    printf 'KEY_ID=%q\nSECRET=%q\nACCOUNT=%q\nEND_EPOCH=%q\n' "${KEY_ID}" "${SECRET}" "${ACCOUNT}" "${END_EPOCH}" > "${CACHE_FILE}" )
}

new_credentials() {
  read -rp  "Access key ID: " KEY_ID
  read -rsp "Secret access key: " SECRET; echo
}

start_session() {
  local use_cache="$1" cached=false
  if [[ "${use_cache}" == "true" ]] && load_cache; then
    cached=true
  else
    new_credentials
  fi

  SANDBOX_ENV=(
    ${CLEAN_ENV[@]+"${CLEAN_ENV[@]}"}
    AWS_CONFIG_FILE="${SANDBOX_DIR}/config"
    AWS_SHARED_CREDENTIALS_FILE="${SANDBOX_DIR}/credentials"
    AWS_ACCESS_KEY_ID="${KEY_ID}"
    AWS_SECRET_ACCESS_KEY="${SECRET}"
    AWS_REGION="${REGION}"
    AWS_DEFAULT_REGION="${REGION}"
  )

  if ! ACCOUNT=$(env "${SANDBOX_ENV[@]}" aws sts get-caller-identity --query Account --output text); then
    echo "Credentials didn't work. Copy them again from the current session." >&2
    clear_cache || true
    return 98
  fi

  if [[ "${cached}" == "false" ]]; then
    read -rp "Time left on the KodeKloud timer (h:mm, Enter for ${HOURS}:00): " LEFT
    LEFT="${LEFT:-${HOURS}:00}"
    if [[ "${LEFT}" =~ ^([0-9]+):([0-5][0-9])$ ]]; then
      END_EPOCH=$(( $(date +%s) + BASH_REMATCH[1] * 3600 + 10#${BASH_REMATCH[2]} * 60 ))
    else
      echo "Couldn't read '${LEFT}', assuming ${HOURS}:00." >&2
      END_EPOCH=$(( $(date +%s) + HOURS * 3600 ))
    fi
    save_cache

    read -rp "Deploy now? [s]tate bucket only, [a]ll stacks, [n]othing (default s): " DEPLOY
    case "${DEPLOY:-s}" in
      a|A) DEPLOY_CMD="./scripts/deploy.sh" ;;
      n|N) DEPLOY_CMD="" ;;
      *)   DEPLOY_CMD="./scripts/deploy.sh 00-remote-state" ;;
    esac
  else
    DEPLOY_CMD=""
  fi

  cat > "${SANDBOX_DIR}/rc" <<EOF
[ -f ~/.bashrc ] && source ~/.bashrc

kk-renew() { exit ${RENEW_CODE}; }

kk_prompt() {
  local left=\$(( ${END_EPOCH} - \$(date +%s) )) colour=32 time choice
  if (( left <= 0 )); then
    echo
    echo "Session expired. Everything in account ${ACCOUNT} is gone, and so is any state stored there."
    read -rp "[n]ew credentials or [e]nd? " choice
    case "\${choice}" in
      n|N) exit ${RENEW_CODE} ;;
      *)   exit ${END_CODE} ;;
    esac
  fi
  (( left < 1800 )) && colour=33
  (( left < 600 ))  && colour=31
  time="\$(( left / 3600 ))h\$(( left % 3600 / 60 ))m left"
  PS1="\[\e[\${colour}m\][kk ${ACCOUNT} ${REGION} \${time}]\[\e[0m\] \w \$ "
}
PROMPT_COMMAND=kk_prompt

# Background heads-up at 10 minutes left and at expiry
( left=\$(( ${END_EPOCH} - \$(date +%s) ))
  (( left > 600 )) && sleep \$(( left - 600 )) && printf '\n\e[31m[kk] 10 minutes left. Run ./scripts/teardown.sh now.\e[0m\n'
  left=\$(( ${END_EPOCH} - \$(date +%s) ))
  (( left > 0 )) && sleep "\$left"
  printf '\n\e[31m[kk] Session expired. Press Enter to renew or end.\e[0m\n'
) 2>/dev/null &
KK_TIMER_PID=\$!
disown
trap 'pkill -P \$KK_TIMER_PID 2>/dev/null; kill \$KK_TIMER_PID 2>/dev/null' EXIT

cd "${REPO_ROOT}"
${DEPLOY_CMD}
echo "Sandboxed: AWS calls here only reach playground account ${ACCOUNT}."
echo "'kk-renew' for new credentials, 'exit' to leave (reopen with ./session.sh)."
EOF

  status=0
  env "${SANDBOX_ENV[@]}" TF_VAR_playground_account_id="${ACCOUNT}" TF_VAR_region="${REGION}" KK_PLAYGROUND=1 \
    bash --rcfile "${SANDBOX_DIR}/rc" -i || status=$?
  return "${status}"
}

use_cache=true
while true; do
  status=0
  start_session "${use_cache}" || status=$?
  use_cache=false
  if [[ "${status}" -eq "${RENEW_CODE}" ]]; then
    if clear_cache; then
      echo "Starting a new session. Old backend.hcl and state point at the dead account: re-run 00-remote-state first."
      rm -f "${REPO_ROOT}/backend.hcl"
    fi
    use_cache=true   # picks up credentials another terminal already renewed
    continue
  elif [[ "${status}" -eq 98 ]]; then
    continue   # bad credentials, ask again
  elif [[ "${status}" -eq "${END_CODE}" ]]; then
    clear_cache || true
    echo "Session ended."
    break
  fi
  echo "Left the sandbox. Credentials stay cached until the session expires: ./session.sh reopens it."
  break
done
