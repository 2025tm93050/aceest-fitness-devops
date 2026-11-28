#!/usr/bin/env bash
# Shared settings for the ACEest deployment scripts (sourced, not run directly).
set -euo pipefail

NS="${K8S_NAMESPACE:-aceest}"
IMAGE_REPO="${IMAGE_REPO:-ghcr.io/2025tm93050/aceest-fitness}"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:30080}"
K8S_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export NS IMAGE_REPO GATEWAY_URL K8S_DIR

log() { printf '\n==> %s\n' "$*"; }

kc() { kubectl -n "$NS" "$@"; }

# image of the first container of a deployment
image_of() { kc get deployment "$1" -o jsonpath='{.spec.template.spec.containers[0].image}'; }

# "version track" of one answer from the gateway, e.g. "1.2.0 canary"
probe() {
    curl -s --max-time 5 "${@:2}" "$GATEWAY_URL/$1/version" \
        | jq -r '"\(.version) \(.track)"' 2>/dev/null || echo "no-answer"
}
