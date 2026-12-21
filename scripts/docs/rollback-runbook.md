# Deployment & Rollback Runbook

## How deployment works
1. CI builds and pushes `ghcr.io/f2024-0283-ui/releaseguard:<commit-sha>` after tests and smoke tests pass.
2. The deploy job SSHes into the VM and runs `scripts/deploy.sh <sha>`.
3. `deploy.sh`: takes a lock, pulls the image, sets `IMAGE_TAG`, restarts the app service, then polls `/health` (30 tries x 2 s).
4. **Healthy:** the tag is saved to `.state/last_healthy_tag`. **Unhealthy:** `rollback.sh` runs automatically and the job exits non-zero.

## State files (`/opt/releaseguard/.state/`)
| File | Purpose |
|---|---|
| `last_healthy_tag` | newest version that passed its health check |
| `previous_tag` | version that was healthy before it |
| `deploy.log` | timestamped log of every deploy/rollback |

## Automatic rollback
Triggered when the new container fails `/health` or fails to start. `rollback.sh` restores the saved tag, restarts the service and re-checks `/health`. Log line `RECOVERY VERIFIED` confirms success.

## Manual operations
```bash
# deploy a specific version
./scripts/deploy.sh <sha>
# roll back to last healthy version
./scripts/rollback.sh
# roll back to a specific version
./scripts/rollback.sh <sha>
# inspect
tail -n 50 .state/deploy.log
docker compose ps
curl -i http://localhost:5000/health
curl -s http://localhost:5000/version
```

## Demo: proving rollback works
1. Deploy a good version: `./scripts/deploy.sh <good_sha>` -> `SUCCESS`.
2. Push a commit that breaks `/health` (e.g. return HTTP 500) but passes unit tests, or on the VM run `./scripts/deploy.sh does-not-exist` for a pull failure.
3. Watch `.state/deploy.log`: `HEALTH CHECK FAILED` -> `Rolling back` -> `RECOVERY VERIFIED`.
4. `curl localhost:5000/version` shows the old version again.

## Troubleshooting
| Symptom | Fix |
|---|---|
| `denied` on pull | GHCR login expired; deploy job logs in with `GITHUB_TOKEN`. Check package visibility/permissions. |
| `No previous healthy version` | First deployment failed; nothing to restore. Fix and redeploy. |
| `Another deployment is running` | Wait, or remove `.state/deploy.lock` if stale. |
| Health check passes slowly | Raise `HEALTH_RETRIES` env var. |
