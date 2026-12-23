const { AttachmentBuilder } = require('discord.js');
const store = require('../utils/store');
const cards = require('../utils/cards');
const ui = require('../utils/ui');
const { colors, levels: cfg } = require('../config');
const { randInt } = require('../utils/helpers');

const lastMessageXp = new Map(); // "guild:user" -> zaman

/** Bir sonraki seviyeye geçmek için gereken XP. */
const needed = (level) => 5 * level * level + 50 * level + 100;

function entry(g, userId) {
  return (g.levels[userId] ??= { xp: 0, level: 0, total: 0, voiceMin: 0, totalXp: 0 });
}

/** XP ekler, seviye atladıysa yeni seviyeyi döndürür (atlamadıysa null). */
function addXp(g, userId, amount) {
  const e = entry(g, userId);
  e.xp += amount;
  e.totalXp += amount;
  let up = false;
  while (e.xp >= needed(e.level)) {
    e.xp -= needed(e.level);
    e.level++;
    up = true;
  }
  return up ? e.level : null;
}

async function applyRoles(member, g, level) {
  const eligible = Object.entries(g.levelRoles)
    .filter(([lvl]) => Number(lvl) <= level)
    .map(([, roleId]) => roleId)
    .filter((id) => member.guild.roles.cache.has(id) && !member.roles.cache.has(id));
  if (eligible.length) await member.roles.add(eligible, 'Seviye ödülü').catch(() => {});
}

async function announce(member, g, level, fallbackChannel) {
  const channelId = g.settings.levelChannel;
  const channel = (channelId && member.guild.channels.cache.get(channelId)) || fallbackChannel;
  if (!channel?.isTextBased()) return;
  const reward = g.levelRoles[level];
  const card = await cards
    .levelUp({
      name: member.displayName,
      avatarUrl: member.displayAvatarURL({ extension: 'png', size: 128 }),
      level,
      reward: reward ? member.guild.roles.cache.get(reward)?.name : undefined,
    })
    .catch(() => null);
  if (card) {
    await channel
      .send({
        content: ui.subtext(`${member} ${level}. levele çıktı, GG`),
        files: [new AttachmentBuilder(card, { name: cards.fileName('seviye', card), description: `${member.displayName} ${level}. seviyeye yükseldi` })],
        allowedMentions: { parse: [] },
      })
      .catch(() => {});
    return;
  }
  await channel
    .send({
      embeds: [
        ui.panel({
          category: 'Seviye',
          description: `${member} **${level}. levele** çıktı, GG.${reward ? `\n${ui.subtext(`Yeni rol ödülü: <@&${reward}>`)}` : ''}`,
          color: colors.gold,
          thumbnail: member.displayAvatarURL(),
        }),
      ],
    })
    .catch(() => {});
}

async function onMessage(message) {
  const g = store.guild(message.guildId);
  if (g.settings.levelDisabled) return;
  const key = `${message.guildId}:${message.author.id}`;
  const now = Date.now();
  if (now - (lastMessageXp.get(key) ?? 0) < cfg.cooldownMs) return;
  lastMessageXp.set(key, now);

  const e = entry(g, message.author.id);
  e.total++;
  const level = addXp(g, message.author.id, randInt(cfg.xpMin, cfg.xpMax));
  store.save();
  if (level) {
    const member = message.member ?? (await message.guild.members.fetch(message.author.id).catch(() => null));
    if (!member) return;
    await applyRoles(member, g, level);
    await announce(member, g, level, message.channel);
  }
}

/** Her dakika: sesli kanalda en az iki kişi olan (kendini sağırlaştırmamış) üyelere XP verir. */
async function voiceTick(client) {
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    if (g.settings.levelDisabled) continue;
    for (const channel of guild.channels.cache.values()) {
      if (!channel.isVoiceBased() || channel.id === guild.afkChannelId) continue;
      const humans = channel.members.filter((m) => !m.user.bot);
      if (humans.size < 2) continue;
      for (const member of humans.values()) {
        if (member.voice.selfDeaf || member.voice.serverDeaf) continue;
        entry(g, member.id).voiceMin++;
        const level = addXp(g, member.id, randInt(8, 14));
        if (level) {
          await applyRoles(member, g, level);
          await announce(member, g, level, null);
        }
      }
    }
  }
  store.save();
}

function ranking(g) {
  return Object.entries(g.levels)
    .filter(([, e]) => e.totalXp > 0)
    .sort((a, b) => b[1].totalXp - a[1].totalXp);
}

module.exports = { needed, entry, addXp, announce, onMessage, voiceTick, ranking };
