# CLAUDE.md

MSP's nsite gateway: the unchanged upstream `hzrd149/nsite-gateway` image plus Caddy as a feed-only filter, deployed on Railway at `*.nsite.musicsideproject.com`. Read `README.md` first; the design and its measurements are in MSP-2.0, `docs/superpowers/specs/2026-11-30-nsite-gateway-design.md`.

## Rules

- **The Caddyfile is the safety boundary.** Only `GET`/`HEAD` of `*.xml` on `*.$NSITE_DOMAIN` passes, with the forced headers (`application/xml`, `Content-Disposition: attachment`, `nosniff`, the CSP, CORS). Do not widen it, drop a header or let a gateway HTML page through without Chad's decision: the domain is MSP's, and the gateway serves anybody's manifest.
- **Do not patch upstream.** Configure it with env (defaults in the `Dockerfile`). Pin both `FROM` lines by digest. On a bump, check every env name against upstream's `src/env.ts` (note `RLEAY_SYNC_INTERVAL` is upstream's spelling).
- **`NOSTR_RELAYS` and MSP's `NSITE_RELAYS`** (`src/utils/nsite.ts` in MSP-2.0) change together.
- **No secrets.** The gateway needs none. Never add one to this public repo.
- **The feed URLs are permanent** once they are in Podcast Index: never change `NSITE_DOMAIN`, the label format or the domain setup of a live deployment.
- **Tests:** `tools/smoke.sh` (CI) for every change; `tools/check.sh` and, for freshness, `tools/freshness.sh` in the agents' sandbox (ports 4000–4099, `docker run --memory --cpus`). `tools/publish.mjs` publishes only to a local relay; never to a public one.
- Deploys, Railway settings and DNS are Chad's (or an agent's with his yes); they cost money or change the live domain.
