const https = require('node:https');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');
const run = promisify(execFile);

function credentials(text) {
  const lines = text.split(/\r?\n/).filter((line) => /LeagueClientUx(?:\.exe)?(?:\s|"|$)/.test(line));
  for (const line of lines) {
    const port = Number(line.match(/--app-port[= ](\d+)/)?.[1]);
    const token = line.match(/--remoting-auth-token[= ]([^"\s]+)/)?.[1];
    if (port > 0 && port <= 65535 && token) return { port, token };
  }
  throw new Error('LoL istemcisi bulunamadı. LoL’ü açıp hesabına giriş yap, ardından tekrar dene.');
}
async function connect() {
  let stdout;
  try {
    ({ stdout } = process.platform === 'win32'
      ? await run('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', "Get-CimInstance Win32_Process -Filter \"Name='LeagueClientUx.exe'\" | Select-Object -ExpandProperty CommandLine"], { timeout: 8000 })
      : await run('/bin/ps', ['-ax', '-o', 'command='], { timeout: 8000 }));
  } catch { throw new Error('LoL bağlantısı okunamadı. İstemcinin açık olduğundan emin ol.'); }
  const { port, token } = credentials(stdout);
  return (method, path, body) => new Promise((resolve, reject) => {
    if (!path.startsWith('/lol-') && !path.startsWith('/riotclient/') && path !== '/swagger/v3/openapi.json' && !path.startsWith('/help')) return reject(new Error('Geçersiz istemci yolu.'));
    const data = body === undefined ? undefined : JSON.stringify(body);
    const req = https.request({ hostname: '127.0.0.1', port, path, method, auth: `riot:${token}`,
      // Only the loopback League client uses its own self-signed certificate. Never used for remote requests.
      rejectUnauthorized: false, headers: { 'Content-Type': 'application/json', ...(data ? { 'Content-Length': Buffer.byteLength(data) } : {}) }, timeout: 6000 }, (res) => {
      let raw = '';
      res.on('data', (chunk) => { raw += chunk; if (raw.length > 20_000_000) req.destroy(); });
      res.on('end', () => {
        if (res.statusCode >= 400) return reject(Object.assign(new Error(`LoL isteği tamamlanamadı (${res.statusCode}).`), { status: res.statusCode }));
        try { resolve(raw ? JSON.parse(raw) : null); } catch { reject(new Error('LoL beklenen yanıtı vermedi.')); }
      });
      res.on('error', () => reject(new Error('LoL bağlantısı kesildi.')));
    });
    req.on('timeout', () => req.destroy());
    req.on('error', () => reject(new Error('LoL’e bağlanılamadı. İstemciyi kontrol et.')));
    req.end(data);
  });
}
module.exports = { connect, credentials };
