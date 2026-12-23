const { MessageFlags } = require('discord.js');
const ui = require('./ui');

const EPHEMERAL = MessageFlags.Ephemeral;

const { ok, fail, warn, info } = ui;
const embed = (description) => info(description);

/** Ephemeral yanıt: reply, deferred ise followUp. Metin ya da embed kabul eder. */
function say(interaction, content) {
  const payload =
    typeof content === 'string'
      ? { content, flags: EPHEMERAL }
      : { ...(content.data ? { embeds: [content] } : content), flags: EPHEMERAL };
  if (interaction.deferred || interaction.replied) return interaction.followUp(payload);
  return interaction.reply(payload);
}

const UNIT_MS = { s: 1000, m: 60_000, h: 3_600_000, d: 86_400_000, w: 604_800_000 };

/** "10m", "2h30m", "1d" -> ms. Geçersizse null. */
function parseDuration(text) {
  if (!text) return null;
  const cleaned = text.trim().toLowerCase().replace(/\s+/g, '');
  let total = 0;
  let consumed = 0;
  for (const match of cleaned.matchAll(/(\d+)([smhdw])/g)) {
    total += Number(match[1]) * UNIT_MS[match[2]];
    consumed += match[0].length;
  }
  if (!total || consumed !== cleaned.length) return null;
  return total;
}

function formatDuration(ms) {
  const parts = [];
  const units = [
    ['gün', 86_400_000],
    ['saat', 3_600_000],
    ['dk', 60_000],
    ['sn', 1000],
  ];
  for (const [name, size] of units) {
    const n = Math.floor(ms / size);
    if (n > 0) parts.push(`${n} ${name}`);
    ms -= n * size;
  }
  return parts.join(' ') || '0 sn';
}

function fillTemplate(text, vars) {
  return text.replace(/\{(\w+)\}/g, (m, key) => (key in vars ? String(vars[key]) : m));
}

function shuffle(array) {
  const a = [...array];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

const randInt = (min, max) => Math.floor(Math.random() * (max - min + 1)) + min;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const unix = (ms) => Math.floor(ms / 1000);

/** Moderatörün ve botun hedef üyenin üstünde olduğunu doğrular. Sorun varsa metin döner, yoksa null. */
function canActOn(interaction, target) {
  const guild = interaction.guild;
  if (target.id === guild.ownerId) return 'Sunucu sahibine işlem yapılamaz.';
  if (target.id === interaction.user.id) return 'Bu işlemi kendinize uygulayamazsınız.';
  if (target.id === guild.members.me.id) return 'Bu işlemi bota uygulayamazsınız.';
  if (interaction.user.id !== guild.ownerId && interaction.member.roles.highest.position <= target.roles.highest.position) {
    return 'Hedef kullanıcının rolü sizinkiyle aynı ya da daha yüksek.';
  }
  if (guild.members.me.roles.highest.position <= target.roles.highest.position) {
    return 'Hedef kullanıcının rolü botun rolüyle aynı ya da daha yüksek. Bot rolünü yukarı taşıyın.';
  }
  return null;
}

/** Sunucunun log kanalına embed gönderir (ayarlıysa). */
async function sendLog(guild, embedOrPayload, channelId) {
  const store = require('./store');
  const id = channelId ?? store.guild(guild.id).settings.logChannel;
  if (!id) return;
  const channel = guild.channels.cache.get(id);
  if (!channel?.isTextBased()) return;
  const payload = embedOrPayload.data ? { embeds: [embedOrPayload] } : embedOrPayload;
  await channel.send(payload).catch(() => {});
}

module.exports = {
  EPHEMERAL,
  embed,
  ok,
  fail,
  warn,
  info,
  say,
  parseDuration,
  formatDuration,
  fillTemplate,
  shuffle,
  randInt,
  sleep,
  unix,
  canActOn,
  sendLog,
};
