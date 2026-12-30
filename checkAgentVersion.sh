#!/bin/bash
set -euo pipefail

# Check latest agent release version
curl -fsSI "https://github.com/microsoft/azure-pipelines-agent/releases/latest" \
  | grep -i "^location:" \
  | grep -Eo "[0-9]+\.[0-9]+\.[0-9]+"
