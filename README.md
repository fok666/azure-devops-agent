# azure-devops-agent

Azure DevOps Self-Hosted Linux Agent. General purpose Docker image with pre-installed tools.

[![CodeQL](https://github.com/fok666/azure-devops-agent/actions/workflows/github-code-scanning/codeql/badge.svg)](https://github.com/fok666/azure-devops-agent/actions/workflows/github-code-scanning/codeql) [![Dependabot Updates](https://github.com/fok666/azure-devops-agent/actions/workflows/dependabot/dependabot-updates/badge.svg)](https://github.com/fok666/azure-devops-agent/actions/workflows/dependabot/dependabot-updates) [![Docker Image CI](https://github.com/fok666/azure-devops-agent/actions/workflows/docker-image.yml/badge.svg)](https://github.com/fok666/azure-devops-agent/actions/workflows/docker-image.yml)

Goals:

- Run anywhere
- Auto scalable
- Self-configurable
- Feature rich
- Customizable


## Features

Bundled tools:

- [Docker-in-Docker](https://learn.microsoft.com/azure/devops/pipelines/agents/docker)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli-linux) (azure-devops & resource-graph extensions)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- [Powershell](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux)
- [Azure Powershell modules](https://learn.microsoft.com/powershell/azure/install-azps-linux)
- [AWS Tools for PowerShell (bundle)](https://aws.amazon.com/powershell/)
- [Kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)
- [Kubelogin](https://github.com/Azure/kubelogin/releases)
- [Kustomize](https://kubectl.docs.kubernetes.io/installation/kustomize/)
- [Helm](https://helm.sh/docs/intro/install/)
- [JQ](https://github.com/jqlang/jq) & [YQ](https://github.com/mikefarah/yq)
- [Terraform](https://developer.hashicorp.com/terraform/install)
- [OpenTofu](https://opentofu.org/docs/intro/install/)
- [Terraspace](https://terraspace.cloud/docs/install/)


## Build configuration

### Multi-Stage Build Architecture

This project uses a **multi-stage Docker build** optimized for maximum layer reusability across different profiles. This architecture significantly improves build times and reduces cache storage requirements:

- **40-60% cache improvement** on shared base layers
- **25-35% faster build times** for subsequent builds
- **55% reduction** in build cache storage
- **NO increase** in final image sizes

For technical details, see [ARCHITECTURE.md](ARCHITECTURE.md).

### Building Custom Images

To build a specific profile:

```bash
# Build minimal profile
docker build --target minimal -t azure-devops-agent:minimal .

# Build full profile  
docker build --target full -t azure-devops-agent:full .

# Build for specific architecture
docker buildx build --platform linux/amd64 --target full -t azure-devops-agent:full-amd64 .
```


## Available Profiles

Pre-configured profiles are available for different use cases. Each profile is built as a separate Docker stage, allowing for optimal layer sharing and caching:

| Profile | Size | Description | Included Tools |
|---------|------|-------------|----------------|
| **minimal** | ~550 MB | Lightweight profile with essential tools only | Azure DevOps Agent, sudo |
| **k8s** | ~850 MB | Kubernetes-focused profile | + Docker, kubectl, kubelogin, kustomize, Helm, jq, yq |
| **iac** | ~1.75 GB | Infrastructure as Code profile with bash-based tools | + Docker, Azure CLI, AWS CLI, Terraform, OpenTofu, Terraspace, jq, yq |
| **iac-pwsh** | ~2.25 GB | Infrastructure as Code profile with PowerShell support | + PowerShell (with Azure & AWS modules) |
| **full** | ~2.45 GB | Complete toolset with all available tools | All tools from k8s + iac-pwsh profiles |

### Using Profiles

Pull a specific profile from the registry:

```bash
# Pull full profile (default)
docker pull ghcr.io/fok666/azure-devops-agent:latest-full

# Pull minimal profile
docker pull ghcr.io/fok666/azure-devops-agent:latest-minimal

# Pull k8s profile
docker pull ghcr.io/fok666/azure-devops-agent:latest-k8s
```

## Ecosystem & Automated Infrastructure Deployment

This image repository is part of the [`fok666/selfhosted-devops`](https://github.com/fok666/selfhosted-devops) ecosystem. Instead of provisioning hosts manually, you can deploy this image with **dynamic scale-to-zero** across AWS, Azure, Kubernetes, or Docker Compose:

- **Interactive Stack Builder:** [Configure Azure DevOps Agent Stack ↗](https://fok666.github.io/selfhosted-devops/?runner=azure-devops-agent&source=fok666&profile=iac)
- **Kubernetes Scale-to-Zero (KEDA ScaledJob):** [Configure KEDA Manifest ↗](https://fok666.github.io/selfhosted-devops/?runner=azure-devops-agent&source=fok666&profile=k8s&target=kubernetes&s2z=1&ephemeral=1) · Templates in [`selfhosted-devops/kubernetes/azure-devops-agent`](https://github.com/fok666/selfhosted-devops/tree/main/kubernetes/azure-devops-agent)
- **AWS EC2 Auto Scaling Group (Spot):** [`selfhosted-devops/aws/azure-devops-agent`](https://github.com/fok666/selfhosted-devops/tree/main/aws/azure-devops-agent)
- **Azure VM Scale Sets (Spot):** [`selfhosted-devops/azure/azure-devops-agent`](https://github.com/fok666/selfhosted-devops/tree/main/azure/azure-devops-agent)
- **AI-Safe Adoption:** See [`selfhosted-devops/AGENTS.md`](https://github.com/fok666/selfhosted-devops/blob/main/AGENTS.md) and [`llms.txt`](https://fok666.github.io/selfhosted-devops/llms.txt).


## References


### Azure Pipelines Agent
https://github.com/Microsoft/azure-pipelines-agent/


### Docker Hub images
https://hub.docker.com/r/fok666/azuredevops


### Azure DevOps Self-Hosted Reference
https://learn.microsoft.com/azure/devops/pipelines/agents/docker


## Running

This agent is intended to run on virtual machines.  
To be able to build Docker images with the agent, docker must be installed on the host and allowed to run in [privileged](https://docs.docker.com/engine/reference/run/#runtime-privilege-and-linux-capabilities) mode.  


``` bash
# Docker install (Ubuntu 24.04+ using signed-by keyring, replacing deprecated apt-key):
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io

# Docker startup:
sudo systemctl start docker
sudo systemctl enable docker

# Get the agent management scripts and make them executable:
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/azure-devops-agent/main/run.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/azure-devops-agent/main/stop.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/azure-devops-agent/main/vmss_monitor.sh
sudo curl -fsSLO https://raw.githubusercontent.com/fok666/azure-devops-agent/main/ec2_monitor.sh
sudo chmod +x run.sh stop.sh vmss_monitor.sh ec2_monitor.sh

# Set the parameters from Azure DevOps (export AZP_TOKEN instead of passing on CLI):
export AZP_URL="https://dev.azure.com/YOUR_ORG"
export AZP_TOKEN="xxxxxxxxxxxxxxxxxxxxxxxxxxx"
export AZP_POOL="YourLinuxAgentPool"

# Start the agents, one agent for each vCPU (default), using the parameters above:
sudo -E ./run.sh fok666/azuredevops:latest-full "$AZP_URL" "" "$AZP_POOL"

# Or specify a custom number of agents (e.g., 4 agents):
sudo -E ./run.sh fok666/azuredevops:latest-full "$AZP_URL" "" "$AZP_POOL" 4
```


## Cloud Provider Support

This project supports graceful shutdown for multiple cloud providers:

### Azure VMSS (Virtual Machine Scale Sets)
- `vmss_monitor.sh`: Monitor Azure VMSS scheduled events for termination notices
- Reference: https://learn.microsoft.com/en-us/azure/virtual-machines/linux/scheduled-events

### AWS EC2 Spot Instances
- `ec2_monitor.sh`: Monitor EC2 spot instance termination notices
- Reference: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/spot-instance-termination-notices.html

### Setup

```bash
# Copy stop script to /opt for monitor scripts to use:
sudo cp stop.sh /opt/stop.sh
sudo chmod +x /opt/stop.sh

# For Azure VMSS - check every minute:
(crontab -l 2>/dev/null; echo "* * * * * /opt/vmss_monitor.sh >> /var/log/vmss_monitor.log 2>&1") | crontab -

# For AWS EC2 Spot - poll every 5 seconds continuously via systemd timer (avoids cron blind spots):
sudo tee /etc/systemd/system/ec2-spot-monitor.service > /dev/null <<'EOF'
[Unit]
Description=AWS EC2 Spot Termination Monitor

[Service]
Type=oneshot
ExecStart=/opt/ec2_monitor.sh
EOF

sudo tee /etc/systemd/system/ec2-spot-monitor.timer > /dev/null <<'EOF'
[Unit]
Description=Run EC2 Spot Termination Monitor every 5 seconds

[Timer]
OnBootSec=10s
OnUnitActiveSec=5s
AccuracySec=1s

[Install]
WantedBy=timers.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now ec2-spot-monitor.timer
```

Both monitor scripts require `curl` and `jq` to be installed.


## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for local build/test commands and pull request guidelines. All participants are expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md). For security issues, see [SECURITY.md](SECURITY.md).

## Planned

- Add Google Compute Cloud (GCP) CLI bundles
- Add GKE auth support
