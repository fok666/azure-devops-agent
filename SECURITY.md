# Security Policy

## Reporting a Vulnerability

Do **not** open a public GitHub issue for security vulnerabilities. Report them privately through [GitHub Security Advisories](https://github.com/fok666/azure-devops-agent/security/advisories/new) with reproduction steps, affected image profile or script, and potential impact.

## Security Practices

- Published multi-arch images are scanned with Trivy (`HIGH` and `CRITICAL` vulnerabilities plus secret scanning), signed keyless with Sigstore Cosign, and built with SPDX SBOMs.
- Pass `AZP_TOKEN` and other credentials via environment variables or secret stores at runtime; never bake tokens into Docker images or commit them to Git.
- Prefer the smallest profile (`minimal`, `k8s`, `iac`) that covers your pipeline requirements to reduce attack surface.
- Review host-level Docker socket mounting (`run.sh`) and sudoers configuration in [ARCHITECTURE.md](ARCHITECTURE.md) before deploying on shared infrastructure.

## Verifying Image Signatures (Cosign)

Published images on `ghcr.io/fok666/azure-devops-agent` are signed using keyless Sigstore Cosign via GitHub Actions OIDC. Verify any published image before deploying it:

```bash
cosign verify \
  --certificate-identity-regexp '^https://github\.com/fok666/azure-devops-agent/\.github/workflows/docker-image\.yml@refs/heads/main$' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  ghcr.io/fok666/azure-devops-agent:latest-iac
```

## Building Zero-Sudo Images

By default, the `agent` user is granted passwordless `sudo` (`/etc/sudoers.d/agent`) for compatibility with pipelines that install packages at runtime. For hardened or shared environments where privilege escalation must be disabled, build your image with `--build-arg ALLOW_SUDO=false` to omit `/etc/sudoers.d/agent`:

```bash
docker build \
  --target iac \
  --build-arg ALLOW_SUDO=false \
  -t azure-devops-agent:iac-nosudo \
  .
```
