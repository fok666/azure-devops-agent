#!/bin/bash
set -euo pipefail

# Azure DevOps Agent Stop Script
# Gracefully stops and removes all Azure DevOps agent containers in parallel

echo "Stopping Azure DevOps agents..."
echo ""

# Collect all agent containers (running or stopped) with exact name prefix
AGENT_CONTAINERS=()
while IFS= read -r name; do
  [ -n "$name" ] && AGENT_CONTAINERS+=("$name")
done < <(docker ps -a --filter "name=^/azp-agent-" --format "{{.Names}}" | sort)

if [ "${#AGENT_CONTAINERS[@]}" -eq 0 ]; then
  echo "No Azure DevOps agent containers found."
  exit 0
fi

echo "Found ${#AGENT_CONTAINERS[@]} agent container(s): ${AGENT_CONTAINERS[*]}"
echo ""

# Stop all containers in parallel so multi-agent VMs complete within spot/VMSS termination windows
STOP_TIMEOUT="${STOP_TIMEOUT:-90}"
echo "Sending graceful stop signal (${STOP_TIMEOUT}s timeout)..."
docker stop -t "${STOP_TIMEOUT}" "${AGENT_CONTAINERS[@]}" > /dev/null 2>&1 || true

# Remove all containers
echo "Removing agent containers..."
docker rm -f "${AGENT_CONTAINERS[@]}" > /dev/null 2>&1 || true

echo ""
echo "All Azure DevOps agents stopped and removed successfully!"
exit 0
