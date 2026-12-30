#!/bin/bash
set -euo pipefail

# Azure VMSS Scheduled Events Monitor
# Monitors Azure VM Scale Set scheduled events for termination signals
# Reference: https://learn.microsoft.com/en-us/azure/virtual-machines/linux/scheduled-events

METADATA_ENDPOINT='http://169.254.169.254/metadata/scheduledevents?api-version=2020-07-01'
STOP_SCRIPT='/opt/stop.sh'

echo "Checking for VMSS scheduled events..."

# Query Azure Instance Metadata Service for scheduled events (keep in memory; no /tmp file)
if ! EVENTS_JSON=$(curl -sf --connect-timeout 2 --max-time 5 "$METADATA_ENDPOINT" -H 'Metadata: true'); then
  echo "Warning: Failed to query Azure IMDS scheduled events endpoint" >&2
  exit 1
fi

# Extract all Terminate event IDs cleanly with jq
ACK_PAYLOAD=$(echo "$EVENTS_JSON" | jq -c '{StartRequests: [.Events[]? | select(.EventType == "Terminate") | {EventId: .EventId}]}')
EVENT_COUNT=$(echo "$ACK_PAYLOAD" | jq '.StartRequests | length')

if [ "$EVENT_COUNT" -gt 0 ]; then
  echo "Terminate event(s) detected (${EVENT_COUNT})! Initiating graceful shutdown..."

  # Start agent shutdown, if script exists and is executable
  if [ -x "$STOP_SCRIPT" ]; then
    echo "Executing stop script: $STOP_SCRIPT"
    "$STOP_SCRIPT"
  else
    echo "Warning: Stop script not found or not executable: $STOP_SCRIPT"
  fi

  # Acknowledge all Terminate events to Azure
  echo "Acknowledging terminate event(s): $ACK_PAYLOAD"
  curl -sf --connect-timeout 2 --max-time 5 -X POST "$METADATA_ENDPOINT" \
    -H 'Metadata: true' \
    -H 'Content-Type: application/json' \
    -d "$ACK_PAYLOAD"
  echo "Event(s) acknowledged successfully"
else
  echo "No termination events scheduled"
fi

exit 0
