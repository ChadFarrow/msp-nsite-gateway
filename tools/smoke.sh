#!/bin/bash
# Smoke test of the filter against a running container. Only local requests;
# no relay, no Blossom server. Used by CI.
# Usage: tools/smoke.sh [port]
set -uo pipefail
P=${1:-8080}
B=http://127.0.0.1:$P
D=${NSITE_DOMAIN:-nsite.musicsideproject.com}
L=664w0elbb08mbgq1rp64h5y4xnglhulcjw43xh8rpr7w9n1tooa8d0625c
fail=0
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
expect() {
  if [ "$2" = "$1" ]; then echo "ok   $3 -> $2"; else echo "FAIL $3 -> $2 (want $1)"; fail=1; fi
}

for _ in $(seq 1 60); do curl -fs "$B/health" >/dev/null && break; sleep 1; done
expect 200 "$(code "$B/health")" "GET /health"

for p in / /index.html /x.js /sites "/search?q=a" /status/x /feed.xml.html; do
  expect 404 "$(code -H "Host: $L.$D" "$B$p")" "GET $p"
done
expect 404 "$(code -X POST -H "Host: $L.$D" "$B/feed.xml")" "POST /feed.xml"
expect 404 "$(code -H "Host: $D" "$B/feed.xml")" "root host /feed.xml"
expect 404 "$(code -H "Host: $L.evil.example" "$B/feed.xml")" "foreign host /feed.xml"
expect "MSP nsite gateway: podcast feeds only" "$(curl -s -H "Host: $L.$D" "$B/")" "refusal body"

exit $fail
