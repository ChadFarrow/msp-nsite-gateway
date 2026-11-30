#!/bin/bash
# Checks a local gateway against a known MSP nsite feed (needs internet for the
# gateway). Read only: GET/HEAD/POST to localhost. Usage: P=<port> tools/check.sh
P=${P:-4047}; D=nsite.musicsideproject.com; B=http://127.0.0.1:$P
MSP=664w0elbb08mbgq1rp64h5y4xnglhulcjw43xh8rpr7w9n1tooa8d0625c; MSPH=8db196236f28a2a62d6f33389bc1a96cd3876b1b111d727bb691e18761080e3f
get() { curl -s -o /tmp/body -D /tmp/hdr -w "%{http_code} %{time_total}s %{size_download}B" -H "Host: $1.$D" "$B$2"; }
feed() { local label=$1 path=$2 want=$3
  for run in cold warm; do r=$(get $label $path); h=$(sha256sum /tmp/body | cut -c1-64)
    echo "$run $path: $r hash=$([ "$h" = "$want" ] && echo OK || echo "MISMATCH($h)")"; done
  grep -iE "^(content-type|content-disposition|x-content-type-options|content-security-policy|access-control-allow-origin|cache-control|etag|last-modified):" /tmp/hdr | tr -d "\r" | sed "s/^/   /"
  head -c 120 /tmp/body | tr "\n" " "; echo; }
echo "== MSP feed (2026-03-28, blossom.primal.net)"; feed $MSP /feed.xml $MSPH
echo "== refusals"
for p in / /index.html /x.js /sites /search?q=a /status/x /feed.xml.html; do echo "GET $p -> $(get $MSP "$p") $(head -c 40 /tmp/body)"; done
echo "POST /feed.xml -> $(curl -s -o /tmp/body -w "%{http_code}" -X POST -H "Host: $MSP.$D" $B/feed.xml) $(head -c 40 /tmp/body)"
echo "root host /feed.xml -> $(curl -s -o /tmp/body -w "%{http_code}" -H "Host: $D" $B/feed.xml) $(head -c 40 /tmp/body)"
echo "other host -> $(curl -s -o /tmp/body -w "%{http_code}" -H "Host: $MSP.evil.example" $B/feed.xml) $(head -c 40 /tmp/body)"
echo "missing xml path -> $(get $MSP /nope.xml) $(head -c 60 /tmp/body | tr "\n" " ")"
grep -i "^content-type" /tmp/hdr | tr -d "\r"
echo "HEAD -> $(curl -s -I -o /dev/null -w "%{http_code}" -H "Host: $MSP.$D" $B/feed.xml)"
echo "health -> $(curl -s -w " %{http_code}" $B/health | head -c 300)"
