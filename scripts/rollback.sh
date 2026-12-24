#!/usr/bin/env bash
# ReleaseGuard rollback script. Usage: ./scripts/rollback.sh [tag]
# With no tag, restores the last known healthy image.
set -Eeuo pipefail

APP_DIR="${APP_DIR:-/opt/releaseguard}"
APP_SERVICE="${APP_SERVICE:-app}"
HEALTH_RETRIES="${HEALTH_RETRIES:-30}"
HEALTH_INTERVAL="${HEALTH_INTERVAL:-2}"
STATE_DIR="$APP_DIR/.state"
LOG_FILE="$STATE_DIR/deploy.log"

mkdir -p "$STATE_DIR"
log() { echo "[$(date -u +%FT%TZ)] [rollback] $*" | tee -a "$LOG_FILE"; }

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

TARGET_TAG="${1:-$(cat "$STATE_DIR/last_healthy_tag" 2>/dev/null || true)}"

if [[ -z "$TARGET_TAG" ]]; then
  log "No previous healthy version recorded (first deployment?). Cannot roll back."
  exit 1
fi

[[ "$TARGET_TAG" =~ ^[a-f0-9]{40}$ ]] || { log "Invalid recovery SHA"; exit 2; }
log "Rolling back to $IMAGE_REPO:$TARGET_TAG"
export RELEASEGUARD_IMAGE="$IMAGE_REPO:$TARGET_TAG"
export APP_VERSION="$TARGET_TAG"

if [[ "${SKIP_PULL:-0}" != "1" ]]; then
  docker compose pull "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || log "Pull failed; trying local image cache."
fi
docker compose up -d --no-deps --no-build "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || { log "Could not start $TARGET_TAG."; exit 1; }

for ((i=1; i<=HEALTH_RETRIES; i++)); do
  if healthy; then
    set_env RELEASEGUARD_IMAGE "$RELEASEGUARD_IMAGE"
    set_env APP_VERSION "$TARGET_TAG"
    current=$(cat "$STATE_DIR/last_healthy_tag" 2>/dev/null || true)
    if [[ "$current" != "$TARGET_TAG" ]]; then
      echo "$current" > "$STATE_DIR/previous_tag"
      echo "$TARGET_TAG" > "$STATE_DIR/last_healthy_tag"
    fi
    log "RECOVERY VERIFIED: $TARGET_TAG is healthy."
    exit 0
  fi
  sleep "$HEALTH_INTERVAL"
done

log "RECOVERY FAILED: $TARGET_TAG did not become healthy."
exit 1
