# Caddy is the feed-only filter in front of the gateway (see Caddyfile).
FROM caddy:2.11.9-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0 AS caddy

# Upstream gateway, unchanged: https://github.com/hzrd149/nsite-gateway (MIT).
# Pinned by digest (deno.json version 3.8.1 at the pin). Bump it on purpose:
# read upstream's changes first and check that every env name below still exists.
FROM ghcr.io/hzrd149/nsite-gateway:master@sha256:ef34889e4c2ce91b09192570bdf71d718acae4e3012a7a6e13a099dca4cb199c

COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
COPY Caddyfile /etc/caddy/Caddyfile
COPY entrypoint.sh /usr/local/bin/msp-entrypoint.sh
RUN mkdir -p /data

# Defaults for MSP's gateway; every one can be overridden on the host.
# NOSTR_RELAYS must include the relays MSP publishes manifests to
# (NSITE_RELAYS in MSP-2.0 src/utils/nsite.ts), or a site is only found
# through its author's own relay list. RLEAY_SYNC_INTERVAL is upstream's spelling.
ENV PORT=8080 \
    NSITE_DOMAIN=nsite.musicsideproject.com \
    NOSTR_RELAYS=wss://relay.damus.io,wss://relay.primal.net,wss://nos.lol,wss://relay.nsite.lol \
    RLEAY_SYNC_INTERVAL=live \
    RELAY_SYNC_LOOKBACK=86400 \
    MANIFEST_STALE_TIME=30 \
    SITE_CACHE_MAX_AGE=30 \
    SITE_LOADING_PAGE=false \
    MAX_FILE_SIZE="4 MiB" \
    BLOB_CACHE_BYTES=268435456 \
    CACHE_PATH=/data/nsite-gateway.kv \
    BLOB_CACHE_DIR=/data/verified-blobs \
    STATS_PATH=/data/stats.db

# Caddy listens on $PORT; the upstream image also declares 3000, which is internal only.
EXPOSE 8080

ENTRYPOINT ["/tini", "--", "/usr/local/bin/msp-entrypoint.sh"]
CMD []
