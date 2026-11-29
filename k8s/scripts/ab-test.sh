#!/usr/bin/env bash
# A/B TESTING demo: users are split between variant A and B, stay on their variant, and can be forced.
# Usage: ab-test.sh [users] | rollback | restore
#   rollback  end the experiment: variant B's Service selects the variant A pods, so every user gets A
#   restore   variant B's Service selects its own pods again
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

point_b_at() {
    kc patch service aceest-variant-b --type merge -p "{\"spec\":{\"selector\":{\"app\":\"$1\"}}}" >/dev/null
    sleep 2 # let every node pick up the new endpoints
    echo "service aceest-variant-b -> pods app=$(kc get service aceest-variant-b -o jsonpath='{.spec.selector.app}')"
}

case "${1:-20}" in
    rollback)
        log "A/B rollback: variant B is switched off, its users are served by variant A"
        point_b_at aceest-variant-a
        exit 0
        ;;
    restore)
        log "A/B restore: variant B serves its users again"
        point_b_at aceest-variant-b
        exit 0
        ;;
esac
users="${1:-20}"

log "1) $users different users (X-User-Id header) - the gateway splits them about 50/50"
for i in $(seq "$users"); do
    probe ab -H "X-User-Id: user-$i"
done | sort | uniq -c | awk '{ printf "  %4d users -> version %-6s %s\n", $1, $2, $3 }'

log "2) The same user asks 5 times - always the same variant (sticky)"
for _ in $(seq 5); do
    printf '  user-7 -> %s\n' "$(probe ab -H "X-User-Id: user-7")"
done

log "3) Cookie set by the gateway keeps a browser on its variant"
curl -s -D - -o /dev/null -H "X-User-Id: user-7" "$GATEWAY_URL/ab/version" \
    | grep -i -E '^(set-cookie|x-ab-variant|x-app-version)' || true

log "4) Forcing a variant with the X-Variant header (for testers)"
printf '  X-Variant: A -> %s\n' "$(probe ab -H "X-Variant: A")"
printf '  X-Variant: B -> %s\n' "$(probe ab -H "X-Variant: B")"
