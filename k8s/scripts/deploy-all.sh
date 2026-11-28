#!/usr/bin/env bash
# Deploy every strategy plus the gateway to the cluster and wait until all pods are ready.
# Re-running it resets blue-green, canary, A/B and shadow to their starting state.
# The rolling-update deployment is only created once: after that Jenkins owns its image.
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

log "Namespace"
kubectl apply -f "$K8S_DIR/00-namespace.yaml"

if kc get deployment aceest-rolling >/dev/null 2>&1; then
    log "Rolling update: already deployed ($(image_of aceest-rolling)), left to Jenkins"
else
    log "Rolling update"
    kubectl apply -f "$K8S_DIR/rolling-update/"
fi

for strategy in blue-green canary ab-testing shadow; do
    log "Strategy: $strategy"
    kubectl apply -f "$K8S_DIR/$strategy/"
done

log "Gateway"
kubectl apply -f "$K8S_DIR/gateway/"
kc rollout restart deployment/aceest-gateway

log "Waiting for every deployment to become ready"
for deployment in $(kc get deployments -o name); do
    kc rollout status "$deployment" --timeout=300s
done

kc get deployments -o wide
log "Gateway: $GATEWAY_URL/"
