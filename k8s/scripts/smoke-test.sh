#!/usr/bin/env bash
# Smoke test a deployment through the gateway.
# Usage: smoke-test.sh <base-url> <expected-version>
#   smoke-test.sh http://localhost:30080/rolling 1.2.0
set -euo pipefail

url="${1:?base url}"
expected="${2:?expected version}"
version=""

for _ in $(seq 1 30); do
    version="$(curl -fsS --max-time 5 "$url/version" 2>/dev/null | jq -r '.version' 2>/dev/null || true)"
    [ "$version" = "$expected" ] && break
    sleep 2
done
if [ "$version" != "$expected" ]; then
    echo "Smoke test FAILED: expected version $expected at $url, got '${version:-no answer}'"
    exit 1
fi

for i in $(seq 1 10); do
    if ! curl -fsS --max-time 5 "$url/health" \
        | jq -e --arg v "$expected" '.status == "ok" and .version == $v' >/dev/null; then
        echo "Smoke test FAILED on health check $i"
        exit 1
    fi
done
curl -fsS --max-time 5 "$url/programs" | jq -e 'length == 3' >/dev/null
echo "Smoke test passed: $url serves version $expected (10/10 health checks, API answering)"
