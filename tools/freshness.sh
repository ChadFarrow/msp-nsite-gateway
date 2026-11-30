#!/bin/bash
# Publish a new version, then poll the gateway until it serves the new hash. Prints seconds.
P=$1; D=nsite.musicsideproject.com
wait_for() { local label=$1 want=$2 start=$(date +%s.%N) n=0
  while :; do n=$((n+1))
    h=$(curl -s -m 30 -H "Host: $label.$D" http://127.0.0.1:$P/feed.xml | sha256sum | cut -c1-64)
    [ "$h" = "$want" ] && { printf "served after %.1fs (%d polls)\n" "$(echo "$(date +%s.%N) - $start" | bc)" $n; return; }
    [ $(echo "$(date +%s.%N) - $start > 120" | bc) = 1 ] && { echo "NOT served after 120s (last $h)"; return; }
    sleep 0.5; done; }
for v in 1 2 3; do
  out=$(node publish.mjs "fresh-$v-$RANDOM"); label=$(echo "$out" | sed -E "s/.*label\":\"([^\"]+).*/\1/"); hash=$(echo "$out" | sed -E "s/.*hash\":\"([^\"]+).*/\1/")
  echo -n "version $v: "; wait_for $label $hash
  sleep 2
done
