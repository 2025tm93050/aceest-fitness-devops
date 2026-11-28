#!/usr/bin/env bash
# Keep calling one strategy for a while and report errors and the versions seen.
# Run it during a rolling update or blue-green switch to prove there is no downtime.
# Usage: load-check.sh <strategy-path> [seconds]
# shellcheck source=common.sh
source "$(dirname "$0")/common.sh"

path="${1:?strategy path, for example rolling}"
seconds="${2:-60}"
results="$(mktemp)"
end=$((SECONDS + seconds))

echo "Calling $GATEWAY_URL/$path/version for ${seconds}s ..."
while [ "$SECONDS" -lt "$end" ]; do
    response="$(curl -s --max-time 3 -w '\n%{http_code}' "$GATEWAY_URL/$path/version" || true)"
    code="${response##*$'\n'}"
    version="$(jq -r '.version' <<<"${response%$'\n'*}" 2>/dev/null || echo "-")"
    echo "$code $version" >>"$results"
    sleep 0.2
done

total="$(wc -l <"$results")"
errors="$(grep -cv '^200 ' "$results" || true)"
echo "requests: $total   failed (non-200): $errors"
echo "answers per version:"
grep '^200 ' "$results" | cut -d' ' -f2 | sort | uniq -c | awk '{ printf "  %5d x version %s\n", $1, $2 }'
rm -f "$results"
