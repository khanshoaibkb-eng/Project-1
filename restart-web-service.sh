#!/usr/bin/env bash
#
# restart-web-service.sh — a small, verified runbook step turned into a script.
# This is the kind of "known-good" reference you check an AI-drafted runbook against.
#
# Scenario: the front-end service "ministry-web" (an nginx + app pair under systemd)
# is returning 502s. This script restarts it SAFELY, with checks before and after.
# Destructive-ish: it stops and starts a service. Read every line before running.

set -euo pipefail

SERVICE="ministry-web.service"
HEALTH_URL="http://127.0.0.1:8080/healthz"
LOG_TAG="restart-web-service"

log() { logger -t "$LOG_TAG" -- "$*"; printf '%s %s\n' "$(date -Is)" "$*"; }

# 1. Confirm the unit actually exists before we touch it.
if ! systemctl cat "$SERVICE" >/dev/null 2>&1; then
  log "ERROR: unit $SERVICE not found on this host. Aborting."
  exit 1
fi

# 2. Capture state for the postmortem BEFORE changing anything.
log "Pre-restart status:"
systemctl is-active "$SERVICE" || true
journalctl -u "$SERVICE" -n 20 --no-pager || true

# 3. Restart (not stop+start) so systemd handles ordering/deps.
log "Restarting $SERVICE"
sudo systemctl restart "$SERVICE"

# 4. Verify the service is actually healthy, not merely "started".
sleep 3
if curl -fsS --max-time 5 "$HEALTH_URL" >/dev/null; then
  log "OK: $SERVICE healthy at $HEALTH_URL"
  exit 0
else
  log "FAIL: $SERVICE restarted but health check failed. Escalate to on-call."
  systemctl status "$SERVICE" --no-pager || true
  exit 2
fi
