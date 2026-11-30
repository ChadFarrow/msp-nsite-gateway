// Read-only: REQ kind 35128 manifests from public relays, list those with an .xml path.
const relays = (process.argv[2] || 'wss://relay.nsite.lol,wss://nos.lol,wss://relay.damus.io,wss://relay.primal.net,wss://nsite.run').split(',');
const found = new Map();
function b36(hex) { return BigInt('0x' + hex).toString(36).padStart(50, '0'); }
async function query(url) {
  return new Promise((resolve) => {
    let ws; const done = () => { try { ws.close(); } catch {} resolve(); };
    const t = setTimeout(done, 15000);
    try { ws = new WebSocket(url); } catch { clearTimeout(t); return resolve(); }
    ws.onopen = () => ws.send(JSON.stringify(['REQ', 'x', { kinds: [35128], limit: 2000 }]));
    ws.onerror = () => { clearTimeout(t); done(); };
    ws.onmessage = (m) => {
      let msg; try { msg = JSON.parse(m.data); } catch { return; }
      if (msg[0] === 'EOSE') { clearTimeout(t); done(); return; }
      if (msg[0] !== 'EVENT') return;
      const ev = msg[2];
      const d = ev.tags.find(t => t[0] === 'd')?.[1];
      const xml = ev.tags.filter(t => t[0] === 'path' && /\.xml$/i.test(t[1] || ''));
      if (!d || !xml.length) return;
      const key = ev.pubkey + ':' + d;
      const prev = found.get(key);
      if (prev && prev.created_at >= ev.created_at) return;
      found.set(key, { pubkey: ev.pubkey, d, created_at: ev.created_at,
        client: ev.tags.find(t => t[0] === 'client')?.[1] || '',
        servers: ev.tags.filter(t => t[0] === 'server').map(t => t[1]),
        paths: xml.map(t => [t[1], t[2]]), relays: [...(prev?.relays || []), url] });
    };
  });
}
await Promise.all(relays.map(query));
const rows = [...found.values()].sort((a, b) => b.created_at - a.created_at);
for (const r of rows) {
  console.log(JSON.stringify({ label: b36(r.pubkey) + r.d, d: r.d, client: r.client,
    date: new Date(r.created_at * 1000).toISOString().slice(0, 10), servers: r.servers, paths: r.paths }));
}
console.error(`total ${rows.length}`);
