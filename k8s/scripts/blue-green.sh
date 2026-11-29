#!/usr/bin/env bash
# BLUE-GREEN: instant switch of all live traffic between the blue and green environments.
# Usage: blue-green.sh status | switch | rollback
#   switch    send live traffic to the idle colour (after checking it is healthy)
#   rollback  switch back to the previous colour - the old pods are still running, so it is instant
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

live_color() { kc get service aceest-bluegreen -o jsonpath='{.spec.selector.color}'; }

point() {
    kc patch service "$1" --type merge -p "{\"spec\":{\"selector\":{\"color\":\"$2\"}}}" >/dev/null
}

show() {
    echo "live service    aceest-bluegreen         -> $(live_color)"
    echo "preview service aceest-bluegreen-preview -> $(kc get service aceest-bluegreen-preview -o jsonpath='{.spec.selector.color}')"
    kc get deployments -l app=aceest-bluegreen \
        -o custom-columns='DEPLOYMENT:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
}

case "${1:-status}" in
    status)
        show
        ;;
    switch | rollback)
        from="$(live_color)"
        if [ "$from" = "blue" ]; then to="green"; else to="blue"; fi
        log "Checking that $to is fully ready before it takes live traffic"
        kc rollout status deployment/aceest-"$to" --timeout=120s
        point aceest-bluegreen "$to"
        point aceest-bluegreen-preview "$from"
        log "$1: live traffic moved $from -> $to in one step ($from stays up as the instant rollback target)"
        show
        ;;
    *)
        echo "Usage: $0 status|switch|rollback" >&2
        exit 2
        ;;
esac
