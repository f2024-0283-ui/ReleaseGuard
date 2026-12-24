# ReleaseGuard CI/CD

Pushes to main and feature/** and pull requests into main run the workflow.
A branch with an open PR can show two runs. Check the event and SHA.

1. Test the Flask app with Python 3.12 in flask-app. Install requirements.txt and run python -m pytest -v tests. Missing or failing tests block the container job.
2. Build the root Dockerfile and start all four services with Compose. The smoke test checks /health, /version, / and /metrics. Grafana must load the dashboard, Alertmanager must be ready and Prometheus must see the app target up.
3. A successful main push or manual run on main transfers the tested image to the publish job. It uses GitHub's built-in GITHUB_TOKEN with packages:write, pushes ghcr.io/f2024-0283-ui/releaseguard:<full-commit-sha> and checks the registry manifest. Look in the workflow summary for the exact tag.
4. The production job requires both scripts and the repository Actions variable DEPLOY_ENABLED set to true. Leave it unset until the VM is prepared.

## Local check

Follow [monitoring setup](monitoring.md) to set GRAFANA_ADMIN_PASSWORD. Free port 5000 first if the old demo is running. From the repository root run:

```sh
docker compose up -d --build --wait
python ci/smoke.py 5000
docker compose down
```

## Deployment agreement with Member 4

Install the current Compose files, monitoring configuration and scripts under /opt/releaseguard on the VM. Configure read-only GHCR access there if the package is private. Set the VM Grafana password outside Git.

Restrict the production environment to main. Configure VM_HOST, VM_USER, VM_SSH_KEY (dedicated private key) and VM_KNOWN_HOSTS (verified OpenSSH entry for port 22) as environment secrets. Verify the host key through the VM console. Never commit secrets.

The runner invokes bash scripts/deploy.sh with the full 40-character commit SHA as its only argument. Export RELEASEGUARD_IMAGE with that value and APP_VERSION with the tag. Pull the tagged image and use Compose with --no-build. Save the previous healthy image and version, then check both /health and /version. If unhealthy, run rollback.sh, verify the old version and return a failing exit status even when recovery succeeds. CI verifies rollback on an isolated runner before publishing. Follow [VM setup](vm-setup.md) and [rollback instructions](rollback-runbook.md) for the separate live verification.

## Demo evidence

Show a failing pytest run and the skipped container job, then a passing run. Feature branches never publish. Compare the main SHA with the registry tag and, after VM setup, the live /version response. Demonstrate rollback on a test VM. Alert recovery alone does not prove rollback.
