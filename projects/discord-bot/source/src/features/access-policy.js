/** Ses kilidi ve kurucu etiket koruması. Guard güvenli listesi tek başına muafiyet sağlamaz. */
const { PermissionFlagsBits: P, PermissionsBitField, Routes, AuditLogEvent } = require('discord.js');
const store = require('../utils/store');
const { sleep } = require('../utils/helpers');

const REASON = 'Erişim koruması: toplu etiket yalnızca kurucuya açık';
const config = (guild) => store.guild(guild.id).settings.accessPolicy ?? {};
const FOUNDER_COMMANDS = new Set(['dmall', '5v5dm', 'duyuru', 'embed', 'kurulum', 'ayarlar', 'otomod', 'rolpanel', 'dogrulama', 'itiraf-kanal', 'ekonomi', 'cekilis', 'guard']);

function founderAllowed(interaction) {
  if (!store.guild(interaction.guildId).settings.accessPolicy?.founderCommands) return true;
  return isFounder(interaction.guild.members.cache.get(interaction.user.id) ?? interaction.member);
}

function requiresFounder(interaction) {
  if (FOUNDER_COMMANDS.has(interaction.commandName)) return true;
  if (interaction.customId?.startsWith('b:') || interaction.customId?.startsWith('u:embed:')) return true;
  const sub = interaction.options?.getSubcommand?.(false);
  return (interaction.commandName === '5v5' && ['panel', 'ayarla', 'rank-rolleri'].includes(sub)) ||
    (interaction.commandName === 'j2c' && ['kur', 'kaldir'].includes(sub)) ||
    (interaction.commandName === 'poro' && sub === 'kur');
}

function isFounder(member) {
  if (!member?.guild) return false;
  const { guild } = member;
  if (member.id === guild.ownerId || member.id === guild.members.me?.id) return true;
  const role = guild.roles.cache.get(config(guild).founderRoleId);
  return Boolean(role && guild.members.me && member.roles.cache.has(role.id) && role.comparePositionTo(guild.members.me.roles.highest) > 0);
}

/** Administrator'ı tüm izinlere aç, fakat kanalın Connect yasaklarını atlama. */
function canConnect(member, channel) {
  let bits = member.permissions.has(P.Administrator, false) ? PermissionsBitField.All : member.permissions.bitfield;
  const overwrites = channel.permissionOverwrites.cache;
  const apply = (overwrite) => {
    if (overwrite) bits = (bits & ~overwrite.deny.bitfield) | overwrite.allow.bitfield;
  };
  apply(overwrites.get(channel.guild.id));
  let deny = 0n;
  let allow = 0n;
  for (const role of member.roles.cache.values()) {
    if (role.id === channel.guild.id) continue;
    const overwrite = overwrites.get(role.id);
    if (overwrite) {
      deny |= overwrite.deny.bitfield;
      allow |= overwrite.allow.bitfield;
    }
  }
  bits = (bits & ~deny) | allow;
  apply(overwrites.get(member.id));
  return (bits & P.Connect) === P.Connect;
}

function voiceDenied(member, channel) {
  if (!member || !channel || !config(channel.guild).lockedVoice || member.user.bot || isFounder(member)) return false;
  const botRole = channel.guild.members.me?.roles.highest;
  if (botRole && member.roles.highest.comparePositionTo(botRole) > 0) return false;
  const room = store.guild(channel.guild.id).j2cRooms[channel.id];
  if (room?.ownerId === member.id) return false;
  return !canConnect(member, channel);
}

// Discord bazı taşıma kayıtlarını birleştirir. Sadece hedef üyesi belli olan kayıt izin sağlar;
// kanala genel bir süreli muafiyet verip ilgisiz kişilerin kilidi aşmasına izin vermeyiz.
const moveCounts = new Map();
const moveReceipts = new Map();
const moveFetches = new Map();
const MOVE_TTL_MS = 5000;

function recordMoves(guild, entries, { baseline = false, now = Date.now() } = {}) {
  const counts = moveCounts.get(guild.id) ?? new Map();
  moveCounts.set(guild.id, counts);
  const receipts = (moveReceipts.get(guild.id) ?? []).filter(r => now - r.at < MOVE_TTL_MS);
  moveReceipts.set(guild.id, receipts);
  for (const entry of entries) {
    if (entry.action_type !== AuditLogEvent.MemberMove) continue;
    const count = Number(entry.options?.count ?? 1);
    const previous = counts.get(entry.id);
    counts.set(entry.id, Math.max(count, previous ?? 0));
    if (baseline || count <= (previous ?? 0)) continue;
    const createdAt = Number(BigInt(entry.id) >> 22n) + 1420070400000;
    if (previous === undefined && now - createdAt > MOVE_TTL_MS) continue;
    const memberId = entry.target_id ?? entry.options?.member_id;
    if (!memberId || !entry.options?.channel_id) continue;
    receipts.push({ memberId, channelId: entry.options.channel_id, executorId: entry.user_id, at: previous === undefined ? createdAt : now });
  }
  while (counts.size > 200) counts.delete(counts.keys().next().value);
}

async function fetchMoves(guild, baseline = false) {
  if (moveFetches.has(guild.id)) return moveFetches.get(guild.id);
  const job = (async () => {
    // discord.js 14'ün AuditLogEntry modeli yeni options.member_id alanını düşürüyor.
    const data = await guild.client.rest.get(Routes.guildAuditLog(guild.id), { query: new URLSearchParams({ action_type: String(AuditLogEvent.MemberMove), limit: '20' }) });
    recordMoves(guild, data.audit_log_entries, { baseline });
  })().finally(() => moveFetches.delete(guild.id));
  moveFetches.set(guild.id, job);
  return job;
}

async function consumeFounderMove(member, channel, enteredAt) {
  const receipts = moveReceipts.get(member.guild.id) ?? [];
  const now = Date.now();
  const receipt = receipts.find(r => r.memberId === member.id && r.channelId === channel.id && r.at >= enteredAt - 1000 && now - r.at < MOVE_TTL_MS);
  if (!receipt) return false;
  // Eşzamanlı olaylarda aynı taşıma kaydı tekrar kullanılamaz.
  receipts.splice(receipts.indexOf(receipt), 1);
  const actor = member.guild.members.cache.get(receipt.executorId) ?? await member.guild.members.fetch(receipt.executorId);
  return isFounder(actor);
}

async function enforceVoice(state, oldState) {
  const { member, channel } = state;
  if (!voiceDenied(member, channel)) return false;
  const enteredAt = Date.now();
  if (oldState?.channelId && config(state.guild).founderMoves) {
    // Taşıma kaydı ses olayından biraz sonra gelebilir. Bu izin yalnız bu giriş için tüketilir.
    for (const delay of [250, 500, 750]) {
      await sleep(delay);
      if (member.voice.channelId !== channel.id || !voiceDenied(member, channel)) return false;
      try {
        await fetchMoves(state.guild);
        if (await consumeFounderMove(member, channel, enteredAt)) return false;
      } catch (err) {
        console.warn('[erişim] ses taşıma kaydı okunamadı:', err.message);
      }
    }
  }
  // Üye REST çağrısından önce başka odaya geçtiyse yeni odasından çıkarma.
  if (member.voice.channelId !== channel.id) return false;
  await member.voice.disconnect('Kilitli ses odasına giriş izni yok');
  console.log(`[erişim] ${member.id}, kilitli ses odasından çıkarıldı (${channel.id})`);
  return true;
}

function canManageRoom(interaction, room) {
  if (interaction.user.id === room.ownerId) return true;
  if (!config(interaction.guild).lockedVoice) return interaction.memberPermissions.has(P.ManageChannels);
  const member = interaction.guild.members.cache.get(interaction.user.id) ?? interaction.member;
  return isFounder(member);
}

function restrictedPermissions(permissions) {
  const bits = permissions.has(P.Administrator, false) ? PermissionsBitField.All : permissions.bitfield;
  return bits & ~(P.Administrator | P.MentionEveryone);
}

async function enforceRole(role) {
  const { guild } = role;
  const cfg = config(guild);
  if (!cfg.massMentions || role.managed) return false;
  if (role.id === cfg.founderRoleId && role.comparePositionTo(guild.members.me.roles.highest) > 0) return false;
  const bits = restrictedPermissions(role.permissions);
  if (bits === role.permissions.bitfield) return false;
  if (!role.editable) throw new Error(`Rol düzenlenemiyor: ${role.name} (${role.id})`);
  await role.setPermissions(bits, REASON);
  return true;
}

async function enforceChannel(channel) {
  if (!channel.guild || channel.isThread() || !channel.permissionOverwrites) return 0;
  const { guild } = channel;
  const cfg = config(guild);
  if (!cfg.massMentions) return 0;
  const founder = guild.roles.cache.get(cfg.founderRoleId);
  const founderId = founder && founder.comparePositionTo(guild.members.me.roles.highest) > 0 ? founder.id : null;
  let changed = 0;
  const everyone = channel.permissionOverwrites.cache.get(guild.id);
  if (!everyone?.deny.has(P.MentionEveryone, false) || everyone.allow.has(P.MentionEveryone, false)) {
    await channel.permissionOverwrites.edit(guild.id, { MentionEveryone: false }, { reason: REASON });
    changed++;
  }
  // Kanal bazındaki bir allow, @everyone yasağını yeniden açmamalı.
  for (const overwrite of channel.permissionOverwrites.cache.values()) {
    if ([guild.id, founderId, guild.ownerId, guild.members.me?.id].includes(overwrite.id)) continue;
    if (!overwrite.allow.has(P.MentionEveryone, false)) continue;
    await channel.permissionOverwrites.edit(overwrite.id, { MentionEveryone: false }, { reason: REASON });
    changed++;
  }
  return changed;
}

const running = new Map();
const dirty = new Set();

/** Açılışta ve izin değişince aynı sunucu üzerinde tek bir düzeltme çalışır. */
function enforceGuild(guild) {
  if (!config(guild).massMentions) return Promise.resolve({ roles: 0, overwrites: 0 });
  if (running.has(guild.id)) {
    dirty.add(guild.id);
    return running.get(guild.id);
  }
  const job = (async () => {
    const result = { roles: 0, overwrites: 0 };
    do {
      dirty.delete(guild.id);
      for (const role of guild.roles.cache.values()) if (await enforceRole(role)) result.roles++;
      for (const channel of guild.channels.cache.values()) result.overwrites += await enforceChannel(channel);
    } while (dirty.has(guild.id));
    return result;
  })().finally(() => running.delete(guild.id));
  running.set(guild.id, job);
  return job;
}

/** İzin ayarı değiştirilirken oluşabilecek gerçek toplu etiketlere ek temizlik. Bildirimi izinler engeller. */
async function onMessage(message) {
  if (!message.guild || message.author?.bot || message.webhookId || !config(message.guild).massMentions) return false;
  if (message.partial) await message.fetch();
  if (!message.mentions.everyone) return false;
  const member = message.member ?? await message.guild.members.fetch(message.author.id);
  if (isFounder(member)) return false;
  await message.delete();
  return true;
}

module.exports = { config, FOUNDER_COMMANDS, founderAllowed, requiresFounder, isFounder, canConnect, voiceDenied, enforceVoice, canManageRoom, restrictedPermissions, enforceRole, enforceChannel, enforceGuild, onMessage, recordMoves, fetchMoves, consumeFounderMove };
