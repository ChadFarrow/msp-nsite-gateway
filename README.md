# msp-nsite-gateway

The [MSP](https://musicsideproject.com) nsite gateway: serves podcast RSS feeds that musicians publish as [NIP-5A](https://github.com/nostr-protocol/nips/blob/master/5A.md) nsites on their own Blossom servers, at

```
https://<50-char base36 pubkey><site id>.nsite.musicsideproject.com/feed.xml
```

The gateway stores no feed and holds no key. The feed is a file on the musician's Blossom server, named by a kind 35128 manifest they sign; any NIP-5A gateway (nsite.lol, nsite.run, this one) serves the same bytes under the same label. The URL itself does name this domain, so the domain and a running gateway must stay for as long as a feed uses it.

Design and measurements: [`docs/superpowers/specs/2026-11-30-nsite-gateway-design.md`](https://github.com/ChadFarrow/MSP-2.0/blob/master/docs/superpowers/specs/2026-11-30-nsite-gateway-design.md) in MSP-2.0 (merged in [#198](https://github.com/ChadFarrow/MSP-2.0/pull/198)).

## How it works

One container:

- **[hzrd149/nsite-gateway](https://github.com/hzrd149/nsite-gateway)** (MIT), unchanged, pinned by digest, on `127.0.0.1:3000`. It reads the manifest from relays, fetches the blob from the manifest's `server` tag or the author's kind 10063 list, and checks its SHA-256 before serving it.
- **Caddy**, on `$PORT`, the only public listener. It is the feed-only filter (`Caddyfile`):
  - passes only `GET`/`HEAD` of paths ending `.xml` on hosts under `*.$NSITE_DOMAIN`; everything else is a plain-text 404, so no web page, script or gateway page is ever served;
  - forces `Content-Type: application/xml; charset=utf-8`, `Content-Disposition: attachment`, `X-Content-Type-Options: nosniff`, `Content-Security-Policy: default-src 'none'; sandbox` and `Access-Control-Allow-Origin: *` — a browser downloads the file instead of rendering it, and podcast apps ignore these headers;
  - replaces the gateway's error pages with a plain-text body that keeps the status;
  - answers `/health` (the gateway's JSON) for the host's health check.

`entrypoint.sh` runs both and exits when either exits, so the host restarts the container.

## Settings

All defaults are in the `Dockerfile`; the host needs no variables. Override any of them on the host if needed.

| Variable | Default | Why |
|---|---|---|
| `NSITE_DOMAIN` | `nsite.musicsideproject.com` | The wildcard the filter accepts; also the gateway's `PUBLIC_DOMAIN` unless that is set |
| `NOSTR_RELAYS` | damus, primal, nos.lol, relay.nsite.lol | Must include MSP's `NSITE_RELAYS` (`src/utils/nsite.ts` in MSP-2.0). Change both together |
| `RLEAY_SYNC_INTERVAL` | `live` | Upstream's spelling. With these defaults a republished feed was served in about 0.1 s (local relay test); without `live` the old feed stayed for about 54 s |
| `RELAY_SYNC_LOOKBACK` | `86400` | Loads one day of manifests at start: about 68 MiB instead of about 300 MiB. On-demand lookups ignore it |
| `MANIFEST_STALE_TIME` | `30` | Fallback re-check if the live subscription drops |
| `SITE_CACHE_MAX_AGE` | `30` | Same edge freshness as MSP's hosted feeds |
| `SITE_LOADING_PAGE` | `false` | A feed URL must never answer with an HTML loading page |
| `MAX_FILE_SIZE` | `4 MiB` | Same cap as MSP's feed proxy; keeps the gateway from serving large files |
| `BLOB_CACHE_BYTES` | `268435456` | 256 MiB of verified blobs; feeds are small |
| `CACHE_PATH`, `BLOB_CACHE_DIR`, `STATS_PATH` | under `/data` | Mount a volume at `/data` so the caches survive a restart |

## Deploy on Railway

1. Make a **new Railway project** for this service only ("Deploy from GitHub repo", this repo). A project of its own keeps anything else off the private network the gateway can reach: it fetches whatever server a stranger's manifest names.
2. Add a **volume** mounted at `/data` (1 GB is plenty).
3. Add the variable `PORT` = `8080`. If the service settings offer a memory limit, set it to 512 MB.
4. Add the **custom domain** `*.nsite.musicsideproject.com`, with target port **8080** (not 3000: that is the gateway behind the filter, reachable only inside the container). Railway shows three DNS records: a CNAME for the wildcard, a CNAME for `_acme-challenge`, and a TXT for ownership.
5. Add those three records at the DNS host of `musicsideproject.com` (Squarespace). If it refuses a wildcard CNAME, stop: the fallback is a separate DNS host for `nsite.musicsideproject.com` by NS delegation.
6. When the certificate is issued, check one known MSP feed (the "MSP 2.0 Test Album" test feed; if its owner republishes it, the hash changes):

   ```sh
   curl -sI https://664w0elbb08mbgq1rp64h5y4xnglhulcjw43xh8rpr7w9n1tooa8d0625c.nsite.musicsideproject.com/feed.xml
   ```

   Expect `200`, the headers above, and an `ETag` equal to `8db196236f28a2a62d6f33389bc1a96cd3876b1b111d727bb691e18761080e3f`.

`railway.json` sets the Dockerfile build, the `/health` check and restart on failure. Never deploy the upstream image by itself: without this repo's Caddy filter it is an open gateway for any website.

**After the first deploy**, open a shell in the container (`railway ssh`) and probe what it can reach — `169.254.169.254` and the rest of `169.254.0.0/16`, the Railway private network, other RFC 1918 ranges, IPv6 ULA. The gateway's fetches reach exactly what the container reaches. Write the result here.

**Cost** (Railway usage prices, 2026-11-30): about $1–2 a month at about 68 MiB of memory and idle CPU. Memory grows slowly as the live subscription collects new manifests; a redeploy resets it.

## Test

- `tools/smoke.sh [port]` — the filter, against a running container, with local requests only. CI runs it on every PR and push to `main`.
- `tools/check.sh` (`P=<port>`) — fetches a known MSP nsite feed through a local container and checks its hash against the manifest, the headers and the refusals. It needs internet access.
- `tools/find-xml-sites.mjs` — read-only query for kind 35128 manifests with an `.xml` path on public relays; prints each site's hostname label.
- `tools/publish.mjs` and `tools/freshness.sh <port>` — publish a test feed with a throwaway key to a **local** relay (`ws://127.0.0.1:4049`) and a local blob folder (`blobs/`), then time how long the gateway takes to serve each new version. Never point them at a public relay. Setup: `cd tools && npm ci`; run a relay (for example `scsibug/nostr-rs-relay`, published on `127.0.0.1:4049`, network alias `relay`) and a static file server over `blobs/` (network alias `blob`, port 8000) on one Docker network, and start the gateway on that network with `NOSTR_RELAYS=ws://relay:8080` and `LOOKUP_RELAYS=ws://relay:8080`.

## Updating

Dependabot proposes new digests monthly. Before merging an upstream bump: read upstream's commits since the pinned one, check that every variable in the `Dockerfile` still exists in its `src/env.ts`, and run `tools/smoke.sh` and `tools/check.sh` against the new image.

## Known gaps

- Upstream sets no `User-Agent` on its outbound fetches (Deno's default). Changing it needs an upstream option; this repo does not patch upstream.
- The first request for a site the gateway has not served since it started is slow: 10–30 s on a fresh cache, about 11 s after a restart with the `/data` volume; later requests take a few milliseconds. MSP's publish flow polls the gateway until the new feed is served, which also warms it.
- Neither Caddy's stock build nor the gateway has a rate limit.

## License

MIT (this repo). The gateway image is hzrd149/nsite-gateway, MIT.
