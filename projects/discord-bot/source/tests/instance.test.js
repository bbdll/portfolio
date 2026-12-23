/** Tek kopya kilidi: çalışan bir bot kopyası (src/index.js) algılanır, ölü ya da alakasız pid algılanmaz. */
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'bot-instance-'));
process.env.BOT_DB_FILE = path.join(dir, 'db.json');
const instance = require('../src/utils/instance');

test('çalışan src/index.js kopyası algılanır; kapanınca algılanmaz', async () => {
  const child = spawn(process.execPath, ['-e', 'setTimeout(() => {}, 10000)', 'src/index.js'], { stdio: 'ignore' });
  await new Promise((r) => setTimeout(r, 300));
  fs.writeFileSync(instance.FILE, String(child.pid));
  assert.equal(instance.runningPid(), child.pid);
  child.kill('SIGKILL');
  await new Promise((r) => child.once('exit', r));
  assert.equal(instance.runningPid(), null, 'ölü pid engel olmamalı');
});

test('bot olmayan bir süreç ya da kendi pid kaydı engel sayılmaz', () => {
  fs.writeFileSync(instance.FILE, String(process.ppid));
  assert.equal(instance.runningPid(), null, 'src/index.js çalıştırmayan süreç engel değil');
  instance.claim();
  assert.equal(Number(fs.readFileSync(instance.FILE, 'utf8')), process.pid);
  assert.equal(instance.runningPid(), null, 'kendi kaydı engel değil');
});

test.after(() => fs.rmSync(dir, { recursive: true, force: true }));
