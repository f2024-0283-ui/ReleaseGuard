#!/usr/bin/env bash
# ReleaseGuard deploy script. Usage: ./scripts/deploy.sh <image_tag>
# Pulls the new image, restarts the app, checks /health, and rolls back automatically on failure.
set -Eeuo pipefail

APP_DIR="${APP_DIR:-/opt/releaseguard}"
APP_SERVICE="${APP_SERVICE:-app}"                  # service name in compose.yaml
HEALTH_RETRIES="${HEALTH_RETRIES:-30}"
HEALTH_INTERVAL="${HEALTH_INTERVAL:-2}"
STATE_DIR="$APP_DIR/.state"
LOG_FILE="$STATE_DIR/deploy.log"
LOCK_FILE="$STATE_DIR/deploy.lock"

NEW_TAG="${1:-}"
[[ -n "$NEW_TAG" ]] || { echo "Usage: $0 <image_tag>"; exit 2; }

mkdir -p "$STATE_DIR"
touch "$STATE_DIR/last_healthy_tag"
log() { echo "[$(date -u +%FT%TZ)] [deploy] $*" | tee -a "$LOG_FILE"; }

# Prevent two deployments from running at once
exec 9>"$LOCK_FILE"
flock -n 9 || { log "Another deployment is running. Aborting."; exit 3; }

cd "$APP_DIR"
umask 077
touch .env

get_env() { grep -E "^$1=" .env | tail -n1 | cut -d= -f2- || true; }
set_env() {
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi
}

GHCR_OWNER="${GHCR_OWNER:-$(get_env GHCR_OWNER)}"
GHCR_OWNER="${GHCR_OWNER:-f2024-0283-ui}"
IMAGE_REPO="${IMAGE_REPO:-ghcr.io/${GHCR_OWNER,,}/releaseguard}"
APP_PORT="${APP_PORT:-$(get_env APP_PORT)}"
APP_PORT="${APP_PORT:-5000}"
healthy() {
  python3 - "$HEALTH_URL" "${VERSION_URL:-${HEALTH_URL%/health}/version}" "$APP_VERSION" <<'PY'
import json, sys, urllib.request

def read(url):
    with urllib.request.urlopen(url, timeout=3) as response:
        if response.status != 200 or response.url != url:
            raise ValueError("Unexpected HTTP response")
        return json.load(response)

try:
    ok = read(sys.argv[1]).get("status") == "healthy" and read(sys.argv[2]).get("version") == sys.argv[3]
except (OSError, ValueError, AttributeError):
    ok = False
sys.exit(0 if ok else 1)
PY
}
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:${APP_PORT}/health}"

NEW_TAG="${NEW_TAG#"$IMAGE_REPO:"}"
[[ "$NEW_TAG" =~ ^[a-f0-9]{40}$ ]] || { log "Expected a full commit SHA for $IMAGE_REPO"; exit 2; }

check_health() {
  for ((i=1; i<=HEALTH_RETRIES; i++)); do
    if healthy; then return 0; fi
    sleep "$HEALTH_INTERVAL"
  done
  return 1
}

PREVIOUS_TAG="$(cat "$STATE_DIR/last_healthy_tag")"
log "Deploying $IMAGE_REPO:$NEW_TAG (last healthy: '${PREVIOUS_TAG:-none}')"

# compose.yaml reads these two variables
export RELEASEGUARD_IMAGE="$IMAGE_REPO:$NEW_TAG"
export APP_VERSION="$NEW_TAG"

# Pull the new image. If this fails, the running version is untouched.
if [[ "${SKIP_PULL:-0}" != "1" ]]; then
  if ! docker compose pull "$APP_SERVICE" >>"$LOG_FILE" 2>&1; then
    log "FAILED to pull $RELEASEGUARD_IMAGE. Current version left running."
    exit 1
  fi
fi

UP_OK=1
docker compose up -d --no-deps --no-build "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || UP_OK=0

if [[ "$UP_OK" == "1" ]] && check_health; then
  echo "$NEW_TAG" > "$STATE_DIR/last_healthy_tag"
  if [[ "$PREVIOUS_TAG" != "$NEW_TAG" ]]; then echo "$PREVIOUS_TAG" > "$STATE_DIR/previous_tag"; fi
  set_env RELEASEGUARD_IMAGE "$RELEASEGUARD_IMAGE"
  set_env APP_VERSION "$NEW_TAG"
  log "SUCCESS: $NEW_TAG is healthy."
  exit 0
fi

log "DEPLOY FAILED for $NEW_TAG (start or health check). Starting automatic rollback."
docker compose logs --tail=50 "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || true
if bash "$APP_DIR/scripts/rollback.sh" "$PREVIOUS_TAG"; then
  log "Rollback succeeded. Deployment of $NEW_TAG FAILED; service restored on $PREVIOUS_TAG."
else
  log "CRITICAL: rollback also failed. Manual intervention required."
fi
exit 1   # non-zero so the GitHub Actions job is marked failed
