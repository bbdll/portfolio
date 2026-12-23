const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { randomBytes } = require('node:crypto');
const { Engine } = require('./engine');
const { connect } = require('./lcu');
function createServer(engine = new Engine(connect)) {
  const token = randomBytes(32).toString('hex');
  const server = http.createServer(async (req, res) => {
    const expected = `127.0.0.1:${server.address().port}`;
    const json = (code, body) => { res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(body)); };
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Content-Security-Policy', "default-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'");
    if (req.headers.host !== expected || (req.headers.origin && req.headers.origin !== `http://${expected}`)) return json(403, { error: 'Yalnızca bu bilgisayardaki panel erişebilir.' });
    const files = { '/': ['index.html', 'text/html'], '/app.js': ['app.js', 'text/javascript'], '/style.css': ['style.css', 'text/css'] };
    for (const font of ['Anton-Regular.ttf','PressStart2P-Regular.ttf','PirataOne-Regular.ttf','Inter-Regular.ttf','Inter-SemiBold.ttf']) files[`/fonts/${font}`] = [`fonts/${font}`, 'font/ttf'];
    if (req.method === 'GET' && files[req.url]) {
      const [file, type] = files[req.url];
      const content = type === 'font/ttf' ? fs.readFileSync(path.join(__dirname, file)) : fs.readFileSync(path.join(__dirname, file), 'utf8').replace('__SESSION_TOKEN__', token);
      res.writeHead(200, { 'Content-Type': `${type}; charset=utf-8` }); return res.end(content);
    }
    if (req.headers['x-lobby-token'] !== token) return json(403, { error: 'Panel oturumu geçersiz. Sayfayı yenile.' });
    try {
      if (req.method === 'GET' && req.url === '/api/status') return json(200, await engine.status());
      if (req.method !== 'POST') return json(404, { error: 'Bulunamadı.' });
      if (req.headers['content-type'] !== 'application/json') return json(415, { error: 'JSON gerekli.' });
      let raw = '';
      for await (const chunk of req) { raw += chunk; if (Buffer.byteLength(raw) > 24_000) return json(413, { error: 'Dosya çok büyük.' }); }
      if (engine.busy) return json(409, { error: 'Önceki işlem devam ediyor.' });
      const body = JSON.parse(raw || '{}');
      if (req.url === '/api/plan') return json(200, engine.load(body));
      if (req.url === '/api/action' && ['create', 'invite', 'team', 'start'].includes(body.action)) return json(200, await engine.act(body.action));
      return json(404, { error: 'Bulunamadı.' });
    } catch (err) { return json(400, { error: err instanceof SyntaxError ? 'Dosya okunamadı. /lollobi dosyasını seç.' : err.message }); }
  });
  server.requestTimeout = 15_000;
  server.headersTimeout = 10_000;
  return server;
}
if (require.main === module) {
  const server = createServer();
  server.listen(0, '127.0.0.1', () => {
    const url = `http://127.0.0.1:${server.address().port}`;
    console.log(`LoL Lobi paneli: ${url}\nKapatmak için bu pencerede Ctrl+C.`);
    const { execFile } = require('node:child_process');
    if (process.platform === 'darwin') execFile('open', [url]);
    else if (process.platform === 'win32') execFile('rundll32.exe', ['url.dll,FileProtocolHandler', url]);
  });
}
module.exports = { createServer };
