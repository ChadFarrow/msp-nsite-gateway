#!/bin/bash
# Runs the upstream gateway on 127.0.0.1:3000 and Caddy (the feed-only filter) on $PORT.
# Either process exiting stops the container, so the host restarts it.
set -euo pipefail
: "${PORT:=8080}"
: "${NSITE_DOMAIN:?NSITE_DOMAIN must be set, e.g. nsite.musicsideproject.com}"
export PORT NSITE_DOMAIN NSITE_HOST=127.0.0.1 NSITE_PORT=3000
# The root host shows gateway pages (which the filter never serves), never a site.
export PUBLIC_DOMAIN="${PUBLIC_DOMAIN:-$NSITE_DOMAIN}"
# /data exists in the image (or is the volume). Do not pre-create BLOB_CACHE_DIR:
# upstream makes it itself and refuses a directory that is not private (0700).
trap 'kill 0' EXIT
cd /app
deno run --frozen --cached-only --unstable-kv -P=gateway main.ts &
caddy run --config /etc/caddy/Caddyfile --adapter caddyfile &
wait -n
