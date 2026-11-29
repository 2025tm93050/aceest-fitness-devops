#!/usr/bin/env bash
# Send N requests through the gateway and count which release / track answered.
# Usage: traffic.sh <strategy-path> [requests] [extra curl options...]
#   traffic.sh canary 100
#   traffic.sh ab 20 -H "X-Variant: B"
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

path="${1:?strategy path, for example canary}"
count="${2:-20}"
shift $(($# >= 2 ? 2 : 1))

echo "GET $GATEWAY_URL/$path/version x $count $*"
for _ in $(seq "$count"); do
    probe "$path" "$@"
done | sort | uniq -c | sort -rn | awk '{ printf "  %4d x  version %-6s track %s\n", $1, $2, $3 }'
