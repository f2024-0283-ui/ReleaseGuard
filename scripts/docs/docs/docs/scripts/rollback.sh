#!/usr/bin/env bash
# ReleaseGuard deploy script. Usage: ./scripts/deploy.sh <image_tag>
# Pulls the new image, restarts the app, checks /health, and rolls back automatically on failure.
set -Eeuo pipefail

APP_DIR="${APP_DIR:-/opt/releaseguard}"
APP_SERVICE="${APP_SERVICE:-web}"                      # service name in compose.yaml (confirm with Member 2)
HEALTH_URL="${HEALTH_URL:-http://localhost:5000/health}"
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
[[ -f .env ]] || cp .env.example .env

set_env() {  # set_env KEY VALUE -> update or append in .env
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi
}

check_health() {
  for ((i=1; i<=HEALTH_RETRIES; i++)); do
    if curl -fsS --max-time 3 "$HEALTH_URL" >/dev/null 2>&1; then return 0; fi
    sleep "$HEALTH_INTERVAL"
  done
  return 1
}

PREVIOUS_TAG="$(cat "$STATE_DIR/last_healthy_tag")"
log "Deploying tag '$NEW_TAG' (last healthy: '${PREVIOUS_TAG:-none}')"

if ! docker compose pull "$APP_SERVICE" 2>/dev/null; then :; fi
set_env IMAGE_TAG "$NEW_TAG"

if ! IMAGE_TAG="$NEW_TAG" docker compose pull "$APP_SERVICE" >>"$LOG_FILE" 2>&1; then
  log "FAILED to pull image tag $NEW_TAG. Restoring .env and keeping current version."
  [[ -n "$PREVIOUS_TAG" ]] && set_env IMAGE_TAG "$PREVIOUS_TAG"
  exit 1
fi

IMAGE_TAG="$NEW_TAG" docker compose up -d --no-deps "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || true

if check_health; then
  echo "$NEW_TAG" > "$STATE_DIR/last_healthy_tag"
  echo "$PREVIOUS_TAG" > "$STATE_DIR/previous_tag"
  log "SUCCESS: $NEW_TAG is healthy."
  docker image prune -f >/dev/null 2>&1 || true
  exit 0
fi

log "HEALTH CHECK FAILED for $NEW_TAG. Starting automatic rollback."
docker compose logs --tail=50 "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || true
if "$APP_DIR/scripts/rollback.sh" "$PREVIOUS_TAG"; then
  log "Rollback succeeded. Deployment of $NEW_TAG FAILED; service restored on $PREVIOUS_TAG."
else
  log "CRITICAL: rollback also failed. Manual intervention required."
fi
exit 1   # non-zero so the GitHub Actions job is marked failed
