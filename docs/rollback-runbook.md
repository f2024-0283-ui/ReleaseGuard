# Deployment and recovery

The deployment job sends the 40-character SHA to scripts/deploy.sh in /opt/releaseguard. The script locks deployments, pulls the GHCR image and restarts only the app without rebuilding. A pull failure leaves the running service alone. Success requires both a healthy response and the expected version.

The first successful release establishes the recovery baseline. The .state directory stores last_healthy_tag, previous_tag and deploy.log. Never commit this directory or the VM's .env file.

If startup or verification fails, the script calls rollback.sh and verifies the restored SHA. The original deployment still exits nonzero. Without a baseline, investigate the logs and deploy a known good SHA first.

## Verify on the VM

```bash
cd /opt/releaseguard
docker compose ps
curl -fsS http://127.0.0.1:5000/health
curl -fsS http://127.0.0.1:5000/version
cat .state/last_healthy_tag
tail -30 .state/deploy.log
```

To restore an earlier successful release manually, first confirm no deployment is active and check that previous_tag is populated. Run `bash scripts/rollback.sh "$(cat .state/previous_tag)"` and repeat the checks above. With no argument the script restores last_healthy_tag.

## Failure demonstration

In GitHub Actions open the container job and expand the automatic rollback step. It runs the actual scripts against a disposable Compose app, replaces the working image with an HTTP server missing the health endpoint, then checks the recovery log, running image, persisted SHA and smoke tests. The bad image stays on the runner. This exercise does not test SSH or the live VM.
