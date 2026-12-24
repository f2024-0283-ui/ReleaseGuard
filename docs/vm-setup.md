# Ubuntu deployment

Use a dedicated deployment account on an Ubuntu VM with Docker Engine, Compose v2, Git, Python 3 and flock installed. Verify Docker access as that account. Allow SSH from the deployment runner. Keep the monitoring ports on loopback and use SSH tunnels to view dashboards.

## Before the first deployment

1. Install the public half of a dedicated deployment key in the account's authorized_keys. Keep the private key outside the repository. Confirm key-based login before changing SSH settings.
2. Clone https://github.com/f2024-0283-ui/ReleaseGuard.git into /opt/releaseguard as the deployment user. For an existing checkout, preserve any local changes and fast-forward main after the deployment PR merges.
3. In that directory, set GRAFANA_ADMIN_PASSWORD to a strong unique value in a private .env file (mode 600). Use the default app service and port 5000. The scripts write RELEASEGUARD_IMAGE and APP_VERSION automatically. If GHCR is private, sign in as the deployment user using read-only package access.
4. Run the checks below to start monitoring before the first release.

```bash
cd /opt/releaseguard
docker compose config -q
docker compose up -d prometheus grafana alertmanager
docker compose ps
```

## GitHub settings

Create the production environment restricted to main. Configure these Actions secrets at environment or repository level.

| Name | Value |
|---|---|
| VM_HOST | VM hostname or IP without a URL prefix |
| VM_USER | SSH deployment account |
| VM_SSH_KEY | Complete dedicated private key, including line breaks |
| VM_KNOWN_HOSTS | OpenSSH host entry matching VM_HOST, verified against the VM console |

Set the repository Actions variable DEPLOY_ENABLED to true only after setup. Under Actions select ReleaseGuard CI/CD Pipeline, Run workflow, main. Confirm the deploy job runs and verify /version against the run's SHA. Keep the VM checkout synchronized if the scripts, Compose or monitoring files change. The workflow deploys the application image only.
