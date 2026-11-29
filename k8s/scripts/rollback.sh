#!/usr/bin/env bash
# ROLLBACK of the rolling-update deployment to the previous revision (or a given one).
# Usage: rollback.sh [revision]
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

deployment=aceest-rolling
log "Rolling back $deployment (currently $(image_of "$deployment"))"
if [ -n "${1:-}" ]; then
    kc rollout undo deployment/"$deployment" --to-revision="$1"
else
    kc rollout undo deployment/"$deployment"
fi
kc rollout status deployment/"$deployment" --timeout=150s
log "Now running $(image_of "$deployment")"
kc rollout history deployment/"$deployment" | tail -n 6
