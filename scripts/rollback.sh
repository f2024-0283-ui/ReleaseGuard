#!/usr/bin/env bash
# ReleaseGuard rollback script. Usage: ./scripts/rollback.sh [tag]
# With no tag, restores the last known healthy image.
set -Eeuo pipefail

APP_DIR="${APP_DIR:-/opt/releaseguard}"
APP_SERVICE="${APP_SERVICE:-web}"
HEALTH_URL="${HEALTH_URL:-http://localhost:5000/health}"
HEALTH_RETRIES="${HEALTH_RETRIES:-30}"
HEALTH_INTERVAL="${HEALTH_INTERVAL:-2}"
STATE_DIR="$APP_DIR/.state"
LOG_FILE="$STATE_DIR/deploy.log"

mkdir -p "$STATE_DIR"
log() { echo "[$(date -u +%FT%TZ)] [rollback] $*" | tee -a "$LOG_FILE"; }

cd "$APP_DIR"
TARGET_TAG="${1:-$(cat "$STATE_DIR/last_healthy_tag" 2>/dev/null || true)}"

if [[ -z "$TARGET_TAG" ]]; then
  log "No previous healthy version recorded (first deployment?). Cannot roll back."
  exit 1
fi

log "Rolling back to $TARGET_TAG"
sed -i "s|^IMAGE_TAG=.*|IMAGE_TAG=$TARGET_TAG|" .env 2>/dev/null || echo "IMAGE_TAG=$TARGET_TAG" >> .env

IMAGE_TAG="$TARGET_TAG" docker compose pull "$APP_SERVICE" >>"$LOG_FILE" 2>&1 || log "Pull failed; trying local image cache."
IMAGE_TAG="$TARGET_TAG" docker compose up -d --no-deps "$APP_SERVICE" >>"$LOG_FILE" 2>&1

for ((i=1; i<=HEALTH_RETRIES; i++)); do
  if curl -fsS --max-time 3 "$HEALTH_URL" >/dev/null 2>&1; then
    log "RECOVERY VERIFIED: $TARGET_TAG is healthy."
    exit 0
  fi
  sleep "$HEALTH_INTERVAL"
done

log "RECOVERY FAILED: $TARGET_TAG did not become healthy."
exit 1
