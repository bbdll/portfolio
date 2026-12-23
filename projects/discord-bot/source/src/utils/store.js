const fs = require('node:fs');
const path = require('node:path');

const FILE = process.env.BOT_DB_FILE ?? path.join(__dirname, '..', '..', 'data', 'db.json');
const SAVE_DELAY_MS = 500;

let data = { guilds: {}, users: {} };
let timer = null;

function load() {
  try {
    data = JSON.parse(fs.readFileSync(FILE, 'utf8'));
    data.guilds ??= {};
    data.users ??= {};
  } catch (err) {
    if (err.code === 'ENOENT') return;
    console.error('[db] db.json okunamadı, yedeği alınıp boş başlanıyor:', err.message);
    try {
      fs.copyFileSync(FILE, `${FILE}.bak-${Date.now()}`);
    } catch {}
    data = { guilds: {}, users: {} };
  }
}

function flush() {
  clearTimeout(timer);
  timer = null;
  fs.mkdirSync(path.dirname(FILE), { recursive: true });
  const tmp = `${FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(data));
  fs.renameSync(tmp, FILE);
}

function save() {
  if (timer) return;
  timer = setTimeout(() => {
    try {
      flush();
    } catch (err) {
      console.error('[db] kaydedilemedi:', err);
    }
  }, SAVE_DELAY_MS);
}

const defaults = () => ({
  settings: {},
  warns: {}, // userId -> [{ id, modId, reason, at }]
  levels: {}, // userId -> { xp, level, total }
  levelRoles: {}, // level -> roleId
  j2cCreators: {}, // channelId -> { categoryId, limit }
  j2cRooms: {}, // channelId -> { ownerId, createdAt }
  matches: {}, // messageId -> match
  players: {}, // userId -> { elo, wins, losses, streak, bestStreak }
  matchCounter: 0,
  tickets: {}, // channelId -> { ownerId, createdAt, number }
  ticketCounter: 0,
  giveaways: {}, // messageId -> giveaway
  afk: {}, // userId -> { reason, since }
  tempBans: {}, // userId -> { until }
  reminders: [], // { id, userId, channelId, text, at }
  economy: {}, // userId -> { balance, lastDaily, lastWork }
  shop: [], // { id, name, roleId, price }
  guard: {}, // bkz. features/guard.js config()
  cases: [], // moderasyon kayıtları { id, type, userId, modId, reason, at }
  caseCounter: 0,
  history: [], // biten 5v5 maçları
  j2cPrefs: {}, // userId -> { name, limit, locked, hidden }
  lolProfiles: {}, // userId -> { role, riotId } (/register)
});

/** Sunucuya ait kayıt nesnesini döndürür (yoksa oluşturur). Değişikliklerden sonra save() çağır. */
function guild(id) {
  const g = (data.guilds[id] ??= {});
  const d = defaults();
  for (const key of Object.keys(d)) g[key] ??= d[key];
  return g;
}

const BACKUP_KEEP = 20;

/** db.json'un zaman damgalı bir kopyasını data/backups altına alır, en eski yedekleri siler. */
function backup(keep = BACKUP_KEEP) {
  if (!fs.existsSync(FILE)) return null;
  flush();
  const dir = path.join(path.dirname(FILE), 'backups');
  fs.mkdirSync(dir, { recursive: true });
  const stamp = new Date().toISOString().replace(/[-:]/g, '').replace('T', '-').slice(0, 13);
  const target = path.join(dir, `db-${stamp}.json`);
  fs.copyFileSync(FILE, target);
  const old = fs.readdirSync(dir).filter((f) => /^db-.*\.json$/.test(f)).sort();
  for (const f of old.slice(0, Math.max(0, old.length - keep))) fs.rmSync(path.join(dir, f), { force: true });
  return target;
}

/** Tüm kullanıcı kayıtları ([id, kayıt] çiftleri). */
const allUsers = () => Object.entries(data.users);

/** Sunucudan bağımsız, kullanıcıya ait kayıt nesnesi (ör. sohbet arkadaşı). */
function user(id) {
  return (data.users[id] ??= {});
}

load();
process.on('exit', () => {
  if (timer) {
    try {
      flush();
    } catch {}
  }
});
for (const sig of ['SIGINT', 'SIGTERM']) {
  process.on(sig, () => process.exit(0));
}

module.exports = { guild, user, allUsers, save, flush, backup };
