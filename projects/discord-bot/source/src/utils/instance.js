/**
 * Aynı anda iki bot kopyası çalışmasın (ör. arka plan servisi açıkken biri `npm start` yazarsa): ikisi de aynı komutlara cevap verir
 * ve aynı veri dosyasına yazar. Çalışan kopyanın pid'i veri klasöründeki bot.pid dosyasında tutulur.
 */
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const DB = process.env.BOT_DB_FILE ?? path.join(__dirname, '..', '..', 'data', 'db.json');
const FILE = path.join(path.dirname(DB), 'bot.pid');

/** Başka bir bot kopyası çalışıyorsa pid'ini, yoksa null döndürür. */
function runningPid() {
  try {
    const pid = Number(fs.readFileSync(FILE, 'utf8'));
    if (!pid || pid === process.pid) return null;
    process.kill(pid, 0);
    const command = execFileSync('ps', ['-p', String(pid), '-o', 'command='], { encoding: 'utf8' });
    return /src[\\/]index\.js/.test(command) ? pid : null;
  } catch {
    return null;
  }
}

/** Bu süreci çalışan kopya olarak kaydeder; kapanınca kaydı siler. */
function claim() {
  fs.mkdirSync(path.dirname(FILE), { recursive: true });
  fs.writeFileSync(FILE, String(process.pid));
  process.on('exit', () => {
    try {
      if (Number(fs.readFileSync(FILE, 'utf8')) === process.pid) fs.rmSync(FILE, { force: true });
    } catch {}
  });
}

module.exports = { runningPid, claim, FILE };
