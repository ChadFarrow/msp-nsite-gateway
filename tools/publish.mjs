// Spike only: publish a test feed to the LOCAL relay (127.0.0.1:4049) and LOCAL blob dir.
// Throwaway key, never used on public relays.
import { generateSecretKey, getPublicKey, finalizeEvent } from 'nostr-tools';
import { bytesToHex, hexToBytes } from 'nostr-tools/utils';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
const keyFile = new URL('./spike-key.hex', import.meta.url);
if (!existsSync(keyFile)) writeFileSync(keyFile, bytesToHex(generateSecretKey()));
const sk = hexToBytes(readFileSync(keyFile, 'utf8').trim());
const pk = getPublicKey(sk);
const version = process.argv[2] || '1';
const xml = `<?xml version="1.0" encoding="UTF-8"?>\n<rss version="2.0"><channel><title>Spike v${version}</title><lastBuildDate>${new Date().toUTCString()}</lastBuildDate></channel></rss>\n`;
const hash = createHash('sha256').update(xml).digest('hex');
const dir = new URL('../blobs/', import.meta.url);
mkdirSync(dir, { recursive: true });
writeFileSync(new URL(hash, dir), xml); writeFileSync(new URL(hash + '.xml', dir), xml);
const ev = finalizeEvent({ kind: 35128, created_at: Math.floor(Date.now() / 1000), content: '',
  tags: [['d', 'spiketest'], ['server', 'http://blob:8000'], ['relay', 'ws://relay:8080'], ['path', '/feed.xml', hash]] }, sk);
const ws = new WebSocket('ws://127.0.0.1:4049');
await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
ws.send(JSON.stringify(['EVENT', ev]));
const ok = await new Promise((res) => { ws.onmessage = (m) => { const msg = JSON.parse(m.data); if (msg[0] === 'OK') res(msg); }; setTimeout(() => res(['TIMEOUT']), 5000); });
ws.close();
const label = BigInt('0x' + pk).toString(36).padStart(50, '0') + 'spiketest';
console.log(JSON.stringify({ label, hash, ok: ok[2] ?? ok[0], msg: ok[3] }));
