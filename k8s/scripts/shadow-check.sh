#!/usr/bin/env bash
# SHADOW demo: users only ever get answers from the live release, while the shadow release
# receives a mirrored copy of every request (its answers are discarded by the gateway).
# Usage: shadow-check.sh [requests]
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

count="${1:-20}"
marker="shadow-check-$(date +%s)"

log "Sending $count requests to $GATEWAY_URL/shadow/version?check=$marker"
for _ in $(seq "$count"); do
    curl -s --max-time 5 "$GATEWAY_URL/shadow/version?check=$marker" | jq -r '"\(.version) \(.track)"'
done | sort | uniq -c | awk '{ printf "  %4d answers from version %-6s track %s\n", $1, $2, $3 }'

sleep 2
live="$(kc logs -l app=aceest-live --tail=-1 --max-log-requests=10 | grep -c "$marker" || true)"
shadow="$(kc logs -l app=aceest-shadow --tail=-1 --max-log-requests=10 | grep -c "$marker" || true)"

log "Requests found in the pod logs"
echo "  live   ($(image_of aceest-live)): $live"
echo "  shadow ($(image_of aceest-shadow)): $shadow (mirrored copies, never returned to users)"
echo
echo "Last mirrored request seen by the shadow pod:"
kc logs -l app=aceest-shadow --tail=-1 --max-log-requests=10 | grep "$marker" | tail -n 1
