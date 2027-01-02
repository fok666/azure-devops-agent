#!/bin/bash
set -e

if [ -z "${AZP_URL:-}" ]; then
  echo 1>&2 "error: missing AZP_URL environment variable"
  exit 1
fi

CREATED_TOKEN_FILE=false
if [ -z "${AZP_TOKEN_FILE:-}" ]; then
  if [ -z "${AZP_TOKEN:-}" ]; then
    echo 1>&2 "error: missing AZP_TOKEN environment variable"
    exit 1
  fi

  AZP_TOKEN_FILE=/azp/.token
  (
    umask 077
    printf '%s' "$AZP_TOKEN" > "$AZP_TOKEN_FILE"
  )
  CREATED_TOKEN_FILE=true
fi

unset AZP_TOKEN

if [ -n "${AZP_WORK:-}" ]; then
  mkdir -p "$AZP_WORK"
fi

CLEANUP_DONE=false
AGENT_PID=""

print_header() {
  local lightcyan='\033[1;36m'
  local nocolor='\033[0m'
  echo -e "${lightcyan}$1${nocolor}"
}

cleanup() {
  if [ "$CLEANUP_DONE" = true ]; then
    return 0
  fi
  CLEANUP_DONE=true

  if [ -n "$AGENT_PID" ] && kill -0 "$AGENT_PID" 2>/dev/null; then
    kill -TERM "$AGENT_PID" 2>/dev/null || true
    wait "$AGENT_PID" 2>/dev/null || true
  fi

  if [ -e config.sh ] && [ -f "$AZP_TOKEN_FILE" ]; then
    print_header "Cleanup. Removing Azure Pipelines agent..."

    # If the agent has running jobs, configuration removal will fail; retry up to 3 times.
    local max_retries=3
    local attempt=1
    while [ "$attempt" -le "$max_retries" ]; do
      if ./config.sh remove --unattended --auth PAT --token "$(cat "$AZP_TOKEN_FILE")"; then
        break
      fi

      if [ "$attempt" -lt "$max_retries" ]; then
        echo "Retrying in 10 seconds (attempt ${attempt}/${max_retries})..."
        sleep 10
      else
        echo 1>&2 "warning: failed to remove agent after ${max_retries} attempts; exiting cleanup."
      fi
      attempt=$((attempt + 1))
    done
  fi

  if [ "$CREATED_TOKEN_FILE" = true ] && [ -f "$AZP_TOKEN_FILE" ]; then
    rm -f "$AZP_TOKEN_FILE"
  fi
}

# Let the agent ignore the token env variables
export VSO_AGENT_IGNORE=AZP_TOKEN,AZP_TOKEN_FILE

# shellcheck source=/dev/null
source ./env.sh

on_exit() {
  local rc=$?
  cleanup
  exit "$rc"
}

# Install signal/exit traps before configuration so termination during registration cleans up
trap on_exit EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

print_header "1. Configuring Azure Pipelines agent..."

./config.sh --unattended \
  --agent "${AZP_AGENT_NAME:-$(hostname)}" \
  --url "$AZP_URL" \
  --auth PAT \
  --token "$(cat "$AZP_TOKEN_FILE")" \
  --pool "${AZP_POOL:-Default}" \
  --work "${AZP_WORK:-_work}" \
  --replace \
  --acceptTeeEula & wait $!

print_header "2. Running Azure Pipelines agent..."

RUN_ARGS=("$@")
if [ "${AZP_ONCE:-}" = "true" ] || [ "${AZP_ONCE:-}" = "1" ]; then
  RUN_ARGS+=("--once")
fi

# Run in background + wait so Bash can handle SIGTERM/SIGINT traps during docker stop.
# Running with --once (or AZP_ONCE=true|1) will shut down the agent after one job is executed.
./run.sh "${RUN_ARGS[@]}" &
AGENT_PID=$!
wait "$AGENT_PID"
