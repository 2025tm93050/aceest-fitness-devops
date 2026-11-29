#!/usr/bin/env bash
# ROLLING UPDATE with automatic rollback (used by Jenkins on every green build).
# Usage: rolling-update.sh <image> [change-cause]
# If the new pods do not become ready before the progress deadline, the previous
# revision is restored with "kubectl rollout undo" and the script fails.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

image="${1:?image, for example $IMAGE_REPO:1.2.0}"
cause="${2:-Update to $image}"
deployment=aceest-rolling

kubectl apply -f "$K8S_DIR/00-namespace.yaml" >/dev/null
if ! kc get deployment "$deployment" >/dev/null 2>&1; then
    log "First deployment: creating $deployment"
    kubectl apply -f "$K8S_DIR/rolling-update/"
    kc rollout status deployment/"$deployment" --timeout=180s
fi
if ! kc get deployment aceest-gateway >/dev/null 2>&1; then
    log "Creating the gateway"
    kubectl apply -f "$K8S_DIR/gateway/"
    kc rollout status deployment/aceest-gateway --timeout=120s
fi

log "Rolling update: $(image_of "$deployment") -> $image"
kc annotate deployment/"$deployment" kubernetes.io/change-cause="$cause" --overwrite >/dev/null
kc set image deployment/"$deployment" aceest="$image"

if ! kc rollout status deployment/"$deployment" --timeout=150s; then
    log "Rollout FAILED - rolling back to the last stable revision"
    kc rollout undo deployment/"$deployment"
    kc rollout status deployment/"$deployment" --timeout=150s
    log "Rolled back to $(image_of "$deployment")"
    exit 1
fi

log "Rollout complete"
kc rollout history deployment/"$deployment" | tail -n 6
kc get pods -l app="$deployment" -o wide
