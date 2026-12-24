#!/usr/bin/env bash
# Only run on a disposable GitHub Actions runner, after the stack smoke test.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]]
export APP_DIR="$PWD" IMAGE_REPO=releaseguard SKIP_PULL=1 HEALTH_INTERVAL=1 HEALTH_RETRIES=12
[[ ! -e .env && ! -e .state ]]
bad=0000000000000000000000000000000000000000
bash scripts/deploy.sh "releaseguard:$GITHUB_SHA"
docker build -t "releaseguard:$bad" - <<EOF
FROM releaseguard:$GITHUB_SHA
CMD ["python", "-m", "http.server", "5000"]
EOF
if bash scripts/deploy.sh "$bad"; then
  echo "Unhealthy deployment unexpectedly succeeded"
  exit 1
fi
grep -F "RECOVERY VERIFIED: $GITHUB_SHA" .state/deploy.log
test "$(cat .state/last_healthy_tag)" = "$GITHUB_SHA"
test "$(docker inspect -f '{{.Config.Image}}' "$(docker compose ps -q app)")" = "releaseguard:$GITHUB_SHA"
python3 ci/smoke.py 5000 "$GITHUB_SHA"
