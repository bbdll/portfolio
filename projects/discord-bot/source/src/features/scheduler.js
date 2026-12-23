/** Arka plan işleri: maç temizliği, çekiliş bitişi, hatırlatıcılar, süreli banlar, guard, ses XP. */
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { sendLog } = require('../utils/helpers');
const match = require('./match');
const giveaways = require('./giveaways');
const stars = require('./stars');
const studio = require('./studio');
const guard = require('./guard');
const cases = require('./cases');
const leveling = require('./leveling');
const companion = require('./companion');

function every(ms, name, fn) {
  let running = false;
  setInterval(async () => {
    if (running) return;
    running = true;
    try {
      await fn();
    } catch (err) {
      console.error(`[zamanlayıcı] ${name}:`, err);
    } finally {
      running = false;
    }
  }, ms);
}

async function reminders(client) {
  const now = Date.now();
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    const due = g.reminders.filter((r) => r.at <= now);
    if (!due.length) continue;
    g.reminders = g.reminders.filter((r) => r.at > now);
    store.save();
    for (const r of due) {
      const payload = {
        content: `<@${r.userId}>`,
        embeds: [ui.panel({ category: 'Hatırlatma', description: r.text, color: colors.gold })],
        allowedMentions: { users: [r.userId] },
      };
      const channel = guild.channels.cache.get(r.channelId);
      const sent = await channel?.send(payload).catch(() => null);
      if (!sent) await client.users.send(r.userId, { embeds: payload.embeds }).catch(() => {});
    }
  }
}

async function tempBans(client) {
  const now = Date.now();
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    for (const [userId, ban] of Object.entries(g.tempBans)) {
      if (ban.until > now) continue;
      delete g.tempBans[userId];
      store.save();
      const done = await guild.bans.remove(userId, 'Süreli yasak sona erdi').then(() => true).catch(() => false);
      if (done) {
        cases.record(guild.id, { type: 'unban', userId, modId: client.user.id, reason: 'Süreli yasak sona erdi' });
        await sendLog(guild, ui.panel({ category: 'Moderasyon', title: 'Süreli yasak sona erdi', description: `<@${userId}> kullanıcısının yasağı otomatik kaldırıldı.`, color: colors.success, timestamp: true }));
      }
    }
  }
}

function start(client) {
  const backup = () => {
    try {
      store.backup();
    } catch (err) {
      console.error('[yedek] alınamadı:', err.message);
    }
  };
  backup();
  every(6 * 3_600_000, 'yedekleme', async () => backup());
  const cleanStudio = () => {
    for (const id of client.guilds.cache.keys()) studio.prune(store.guild(id));
  };
  cleanStudio();
  every(3_600_000, 'atölye arşivi', cleanStudio);
  every(15_000, 'maç temizliği', () => match.sweep(client));
  every(15_000, 'çekilişler', () => giveaways.tick(client));
  every(15_000, 'dilekler', () => stars.tick(client));
  every(15_000, 'hatırlatıcılar', () => reminders(client));
  every(30_000, 'süreli yasaklar', () => tempBans(client));
  every(30_000, 'guard', () => guard.tick(client));
  every(60_000, 'ses XP', () => leveling.voiceTick(client));
  every(10 * 60_000, 'sohbet arkadaşı', () => companion.proactiveTick(client));
}

module.exports = { start };
