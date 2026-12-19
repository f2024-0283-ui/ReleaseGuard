# ReleaseGuard CI/CD

Pushes to main and feature/** and pull requests targeting main run the workflow.
A branch push and an open PR can produce two runs. Check the event in Actions.

## Before the team app is ready

On a feature branch or PR with no app, tests, requirements.txt or Dockerfile,
CI runs the isolated Python demo in ci/demo. A green demo proves only the
pipeline wiring. Never merge a demo-only PR into main. A partial app fails
selection so missing team files cannot silently trigger demo tests.
Bring both teammates' changes into an integration branch before merging
to main. Remove ci/demo and the demo selection once integration is complete.

To test failure handling on a feature branch, temporarily change the expected
health status in ci/demo/test_app.py to 503, commit and push. The test job
should fail and container should be skipped. Restore 200 and push again.
Publishing and deployment are already excluded on feature branches.
Keep the red and green run links for the viva.

## Team integration

- Member 1 supplies app/main.py, requirements.txt and tests/. Use Python 3.12.
  Run python -m pytest -v tests from the root. No collected tests fails CI.
- Member 2 supplies a root Dockerfile. Listen on 0.0.0.0:5000, accept APP_VERSION
  and serve GET /health with HTTP 200 when ready. The container must start
  without production secrets. Exclude ci/demo and local secrets in .dockerignore.
- Only a main push with real files and both jobs green can upload the tested
  image and push ghcr.io/f2024-0283-ui/releaseguard:<full-commit-sha>.
  GitHub supplies GITHUB_TOKEN. Only publish requests packages:write.
  Verify the package tag matches the commit. No latest tag is used.
- Member 4 installs scripts/deploy.sh under /opt/releaseguard on the VM.
  It receives one full image reference, pulls that image, supplies its SHA as
  APP_VERSION to Compose, checks health, rolls back on failure, verifies
  recovery and exits nonzero on a failed release even after recovery.
  For private GHCR images configure read-only package access on the VM.

## Enable deployment only after VM setup

Create a production environment restricted to main. Set VM_HOST (hostname),
VM_USER, VM_SSH_KEY (dedicated private key) and VM_KNOWN_HOSTS (verified
OpenSSH host entry for port 22) as environment secrets. Verify the host key
with Member 4 through the VM console. Never commit these values.
Set the repository Actions variable DEPLOY_ENABLED to true when ready.
Until then the deploy job is skipped. A successful publish alone does not
confirm deployment.

For the live demo confirm /version matches the pushed SHA, then test a
controlled unhealthy deployment on a disposable VM and verify restoration
of the previous SHA. Save run links and report AI assistance as required.
