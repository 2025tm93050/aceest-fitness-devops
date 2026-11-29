#!/usr/bin/env bash
# CANARY: stable and canary pods sit behind one Service, so the traffic share follows the pod count.
# Usage: canary.sh status | start | increase | promote | rollback
#   start     4 stable + 1 canary  -> ~20% canary
#   increase  2 stable + 2 canary  -> ~50% canary
#   promote   stable gets the canary image, canary scaled to 0 -> 100% new release
#   rollback  canary scaled to 0  -> 100% last stable release
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

scale() {
    kc scale deployment/aceest-stable --replicas="$1" >/dev/null
    kc scale deployment/aceest-canary --replicas="$2" >/dev/null
    kc rollout status deployment/aceest-stable --timeout=120s >/dev/null
    kc rollout status deployment/aceest-canary --timeout=120s >/dev/null
}

show() {
    stable="$(kc get deployment aceest-stable -o jsonpath='{.status.readyReplicas}')"
    canary="$(kc get deployment aceest-canary -o jsonpath='{.status.readyReplicas}')"
    stable="${stable:-0}"
    canary="${canary:-0}"
    total=$((stable + canary))
    share=0
    if [ "$total" -gt 0 ]; then share=$((100 * canary / total)); fi
    echo "stable: $stable pod(s) $(image_of aceest-stable)"
    echo "canary: $canary pod(s) $(image_of aceest-canary)"
    echo "expected canary share: ${share}%"
}

case "${1:-status}" in
    status) ;;
    start)
        log "Canary start: 4 stable + 1 canary"
        scale 4 1
        ;;
    increase)
        log "Canary increase: 2 stable + 2 canary"
        scale 2 2
        ;;
    promote)
        image="$(image_of aceest-canary)"
        log "Promote: stable track now runs $image"
        kc scale deployment/aceest-stable --replicas=4 >/dev/null
        kc set image deployment/aceest-stable aceest="$image"
        kc rollout status deployment/aceest-stable --timeout=150s
        kc scale deployment/aceest-canary --replicas=0 >/dev/null
        ;;
    rollback)
        log "Rollback: canary removed, all traffic back on the stable release"
        scale 4 0
        ;;
    *)
        echo "Usage: $0 status|start|increase|promote|rollback" >&2
        exit 2
        ;;
esac
show
