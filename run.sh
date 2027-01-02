#!/bin/bash
set -euo pipefail

# Azure DevOps Self-Hosted Agent Script
# Reference: https://learn.microsoft.com/en-us/azure/devops/pipelines/agents/docker

AGENT_IMAGE="${1:-}"
AZP_URL="${2:-${AZP_URL:-}}"
if [ -n "${3:-}" ]; then
  echo "Warning: Passing AZP_TOKEN as a CLI argument exposes it in shell history and process listings. Prefer exporting AZP_TOKEN in the environment." >&2
  AZP_TOKEN="$3"
else
  AZP_TOKEN="${AZP_TOKEN:-}"
fi
AZP_POOL="${4:-${AZP_POOL:-Default}}"
AGENT_COUNT="${5:-}"
DOCKER_PRIVILEGED="${DOCKER_PRIVILEGED:-false}"

USAGE_HELP="Usage: $0 <AGENT_IMAGE> <AZP_URL> [AZP_TOKEN] [AZP_POOL] [AGENT_COUNT]

Parameters:
  AGENT_IMAGE     - Docker image name for Azure DevOps agent
  AZP_URL         - Azure DevOps organization URL (or set AZP_URL env var)
                    Example: https://dev.azure.com/yourorganization
  AZP_TOKEN       - Azure DevOps Personal Access Token (recommended: set AZP_TOKEN env var)
                    Create at: User Settings > Personal access tokens
                    Required scopes: Agent Pools (Read & manage)
  AZP_POOL        - Agent pool name (default: 'Default')
                    Create/view at: Organization Settings > Agent pools
  AGENT_COUNT     - Number of agent instances (default: auto-detect from CPU count)

Environment variables:
  DOCKER_PRIVILEGED - Set to 'true' to run with --privileged (default: 'false')

Example:
  export AZP_TOKEN=\"****************\"
  $0 azp-agent:4.266.2 https://dev.azure.com/myorg \"\" \"MyPool\" 4
"

# Validate required parameters
if [ -z "$AGENT_IMAGE" ]; then
  echo "Error: AGENT_IMAGE is required" >&2
  echo "$USAGE_HELP" >&2
  exit 1
fi

if [ -z "$AZP_URL" ]; then
  echo "Error: AZP_URL is required" >&2
  echo "$USAGE_HELP" >&2
  exit 1
fi

if [ -z "$AZP_TOKEN" ]; then
  echo "Error: AZP_TOKEN is required (pass via AZP_TOKEN env var or argument 3)" >&2
  echo "$USAGE_HELP" >&2
  exit 1
fi

# Validate Azure DevOps URL format
if [[ ! "$AZP_URL" =~ ^https://dev\.azure\.com/[^/]+/?$ ]]; then
  echo "Error: Invalid AZP_URL format. Must be https://dev.azure.com/organization" >&2
  exit 1
fi

# Get total CPU count from the system
CPU_COUNT=$(lscpu -p=CPU 2>/dev/null | grep -cv "^#" || sysctl -n hw.ncpu 2>/dev/null || echo "2")

# Set agent count (use provided value or default to CPU count)
AGENT_COUNT=${AGENT_COUNT:-$CPU_COUNT}

# Limit the number of vCPU count per agent to 2 when there are more than 1 vCPU available, cap it to 1 vCPU otherwise
MAX_CPU=$((CPU_COUNT > 1 ? 2 : 1))

# Get the Docker socket endpoint from current context
DOCKER_SOCK_ENDPOINT=$(docker context inspect 2>/dev/null | jq -r '.[]|.Endpoints.docker.Host' || echo "unix:///var/run/docker.sock")

# Extract socket path
DOCKER_SOCK_PATH=${DOCKER_SOCK_ENDPOINT#unix://}
DOCKER_SOCK_PATH=${DOCKER_SOCK_PATH:-/var/run/docker.sock}

# Detect agent UID/GID inside the image so mounted work directories are writable by the non-root agent user
AGENT_UID=$(docker run --rm --entrypoint id "$AGENT_IMAGE" -u 2>/dev/null || echo "")
AGENT_GID=$(docker run --rm --entrypoint id "$AGENT_IMAGE" -g 2>/dev/null || echo "")

# Detect Docker socket GID so the non-root agent user can access Docker without --privileged
DOCKER_GID=""
if [ -S "${DOCKER_SOCK_PATH}" ]; then
  DOCKER_GID=$(stat -c '%g' "${DOCKER_SOCK_PATH}" 2>/dev/null || stat -f '%g' "${DOCKER_SOCK_PATH}" 2>/dev/null || true)
fi

DOCKER_EXTRA_ARGS=()
if [ -n "$DOCKER_GID" ]; then
  DOCKER_EXTRA_ARGS+=(--group-add "$DOCKER_GID")
fi
if [ "$DOCKER_PRIVILEGED" = "true" ]; then
  # SECURITY NOTE: --privileged mode grants extended privileges to the container.
  # Leave DOCKER_PRIVILEGED=false unless your workloads explicitly require it.
  DOCKER_EXTRA_ARGS+=(--privileged)
fi

echo "Starting $AGENT_COUNT Azure DevOps agent(s)..."
echo "Image: $AGENT_IMAGE"
echo "Organization: $AZP_URL"
echo "Agent Pool: $AZP_POOL"
echo "CPUs per agent: $MAX_CPU"
echo "Privileged mode: $DOCKER_PRIVILEGED"
echo ""

# Launch agents
for R in $(seq 1 "$AGENT_COUNT"); do
  AGENT_NAME="azp-agent-$(hostname)-$R"
  WORK_DIR="/mnt/azp-agent${R}/_work"
  CONTAINER_NAME="azp-agent-$R"

  # Create work directory and ensure ownership/permissions for the container's agent user
  sudo mkdir -p "$WORK_DIR"
  if [ -n "$AGENT_UID" ] && [ -n "$AGENT_GID" ]; then
    sudo chown "${AGENT_UID}:${AGENT_GID}" "$WORK_DIR"
  else
    sudo chmod 0777 "$WORK_DIR"
  fi

  echo "Starting agent $R/$AGENT_COUNT: $AGENT_NAME"

  # Check if container already exists
  if grep -q "^${CONTAINER_NAME}$" < <(docker ps -a --format '{{.Names}}'); then
    echo "  Removing existing container: $CONTAINER_NAME"
    docker rm -f "$CONTAINER_NAME" > /dev/null 2>&1 || true
  fi

  docker run \
    "${DOCKER_EXTRA_ARGS[@]}" \
    --tty \
    --detach \
    --cpus="${MAX_CPU}" \
    -e AZP_URL="$AZP_URL" \
    -e AZP_TOKEN="$AZP_TOKEN" \
    -e AZP_POOL="$AZP_POOL" \
    -e AZP_AGENT_NAME="$AGENT_NAME" \
    -e AZP_WORK="/_work" \
    -v "$DOCKER_SOCK_PATH":/var/run/docker.sock \
    -v "$WORK_DIR":/_work \
    --restart unless-stopped \
    --name "$CONTAINER_NAME" \
    "$AGENT_IMAGE"

  echo "  Container $CONTAINER_NAME started successfully"
done

echo ""
echo "All agents started successfully!"
echo ""
echo "To check agent status:"
echo "  docker ps --filter name=azp-agent"
echo ""
echo "To view agent logs:"
echo "  docker logs -f azp-agent-1"
echo ""
echo "To verify agent registration in Azure DevOps:"
echo "  Go to Organization Settings > Agent pools > $AZP_POOL"
echo ""
echo "To stop all agents:"
echo "  ./stop.sh"
