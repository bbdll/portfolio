/**
 * Guard: sunucuyu yetkili hesap ele geçirmelerine, toplu silme/ban saldırılarına ve raid'e karşı korur.
 * Yapılan izinsiz işlemi geri alır, işlemi yapanı cezalandırır. Sunucu sahibi, botun kendisi ve güvenli listedekiler muaftır.
 * Bot "Yönetici" yetkisine ve rol sıralamasında en üste sahip olmalıdır.
 */
const { AuditLogEvent: Audit, PermissionFlagsBits: P, PermissionsBitField } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { sendLog, sleep, unix } = require('../utils/helpers');

const DANGEROUS = new PermissionsBitField([P.Administrator, P.ManageGuild, P.ManageRoles, P.ManageChannels, P.ManageWebhooks, P.BanMembers, P.KickMembers]);

const MODULES = {
  kanal: 'Kanal koruması',
  rol: 'Rol koruması',
  yetki: 'Yetki koruması',
  bot: 'Bot ekleme koruması',
  webhook: 'Webhook koruması',
  banlimit: 'Toplu ban/kick koruması',
  sunucu: 'Sunucu ayarı koruması',
};

const PUNISHMENTS = {
  ban: 'Yasakla',
  kick: 'Sunucudan at',
  roller: 'Tüm rollerini al',
};

const RAID_MODE_MS = 10 * 60 * 1000;

/** Sunucunun guard ayarlarını eksik alanları doldurarak döndürür. */
function config(guildId) {
  const g = store.guild(guildId);
  const c = (g.guard ??= {});
  c.enabled ??= false;
  c.punishment ??= 'ban';
  c.modules = { kanal: true, rol: true, yetki: true, bot: true, webhook: true, banlimit: true, sunucu: true, ...c.modules };
  c.whitelistUsers ??= [];
  c.whitelistRoles ??= [];
  c.limit ??= { count: 3, seconds: 60 };
  c.raid ??= { active: false, until: 0, threshold: 0, seconds: 10, minAgeDays: 0 };
  return c;
}

/**
 * Yönetici yetkili rolleri (bot rolleri hariç) güvenli listeye ekler; bu rollerdeki üyeler guard'a takılmaz.
 * Yeni eklenen rolleri döndürür.
 */
function trustAdminRoles(guild) {
  const cfg = config(guild.id);
  const added = [];
  for (const role of guild.roles.cache.values()) {
    if (role.managed || role.id === guild.id || !role.permissions.has(P.Administrator)) continue;
    if (!cfg.whitelistRoles.includes(role.id)) {
      cfg.whitelistRoles.push(role.id);
      added.push(role);
    }
  }
  store.save();
  return added;
}

/**
 * Bot rolünün üstünde olup güvenli listede olmayan roller. Bunları taşıyan biri saldırı yaparsa bot ceza veremez.
 * Üstteki rol güvenli listedeyse (ör. kurucu rolü) sorun yoktur.
 */
function untrustedRolesAbove(guild) {
  const cfg = config(guild.id);
  const mine = guild.members.me.roles.highest.position;
  return [...guild.roles.cache.values()].filter((r) => r.position > mine && !cfg.whitelistRoles.includes(r.id));
}

const isActive = (cfg, module) => cfg.enabled && cfg.modules[module];

function isTrusted(guild, cfg, userId) {
  if (!userId) return true;
  if (userId === guild.client.user.id || userId === guild.ownerId) return true;
  if (cfg.whitelistUsers.includes(userId)) return true;
  const member = guild.members.cache.get(userId);
  return Boolean(member?.roles.cache.some((r) => cfg.whitelistRoles.includes(r.id)));
}

/** Denetim günlüğünden son birkaç saniyedeki ilgili kaydı bulur (kayıt gecikebildiği için birkaç kez dener). */
async function findEntry(guild, type, targetId, tries = 4) {
  for (let i = 0; i < tries; i++) {
    const logs = await guild.fetchAuditLogs({ type, limit: 6 }).catch(() => null);
    const entry = logs?.entries.find((e) => (!targetId || e.targetId === targetId) && Date.now() - e.createdTimestamp < 20_000);
    if (entry) return entry;
    await sleep(500);
  }
  return null;
}

async function punish(guild, cfg, userId, reason) {
  const member = guild.members.cache.get(userId) ?? (await guild.members.fetch(userId).catch(() => null));
  try {
    if (cfg.punishment === 'kick') {
      if (!member) return 'Sunucuda değil';
      await member.kick(`Guard: ${reason}`);
      return 'Sunucudan atıldı';
    }
    if (cfg.punishment === 'roller') {
      if (!member) return 'Sunucuda değil';
      await member.roles.set(member.roles.cache.filter((r) => r.managed).map((r) => r.id), `Guard: ${reason}`);
      return 'Rolleri alındı';
    }
    await guild.members.ban(userId, { reason: `Guard: ${reason}` });
    return 'Yasaklandı';
  } catch (err) {
    return `Cezalandırılamadı (${err.message})`;
  }
}

async function report(guild, { title, executorId, detail, outcome, reverted }) {
  const g = store.guild(guild.id);
  const channelId = g.settings.guardLogChannel ?? g.settings.logChannel;
  const fields = [
    { name: 'İşlemi yapan', value: executorId ? `<@${executorId}>\n${ui.subtext(executorId)}` : 'Bilinmiyor', inline: true },
    { name: 'Ceza', value: outcome ?? '—', inline: true },
  ];
  if (reverted !== undefined) fields.push({ name: 'Geri alma', value: reverted ? 'yapıldı' : 'yapılamadı', inline: true });
  if (detail) fields.push({ name: 'Detay', value: detail.slice(0, 1000) });
  await sendLog(guild, ui.panel({ category: 'Guard', title, color: colors.error, fields, timestamp: true }), channelId);
}

/** Ortak akış: yetkisiz mi? -> geri al -> cezalandır -> raporla. */
async function handleViolation(guild, cfg, { module, entry, title, detail, revert }) {
  if (!isActive(cfg, module) || !entry?.executorId) return;
  const executorId = entry.executorId;
  if (isTrusted(guild, cfg, executorId)) return;
  let reverted;
  if (revert) {
    try {
      await revert();
      reverted = true;
    } catch (err) {
      console.error(`[guard] ${title} geri alınamadı:`, err.message);
      reverted = false;
    }
  }
  const outcome = await punish(guild, cfg, executorId, title);
  await report(guild, { title, executorId, detail, outcome, reverted });
}

/* ------------------------------------------------------------------ */
/* Kanal bütünlüğü                                                     */
/* ------------------------------------------------------------------ */

const parents = new Map(); // kanalId -> üst kategori id (silinen kategorinin alt kanallarını geri taşımak için)

function trackChannel(channel) {
  if (channel.guild && !channel.isThread()) parents.set(channel.id, channel.parentId);
}

function seed(client) {
  for (const guild of client.guilds.cache.values()) for (const channel of guild.channels.cache.values()) trackChannel(channel);
}

async function onChannelCreate(channel) {
  if (!channel.guild || channel.isThread()) return;
  trackChannel(channel);
  const cfg = config(channel.guild.id);
  if (!isActive(cfg, 'kanal')) return;
  const entry = await findEntry(channel.guild, Audit.ChannelCreate, channel.id);
  await handleViolation(channel.guild, cfg, {
    module: 'kanal',
    entry,
    title: 'İzinsiz kanal oluşturma',
    detail: `#${channel.name} (${channel.id})`,
    revert: () => channel.delete('Guard: izinsiz kanal'),
  });
}

async function onChannelDelete(channel) {
  if (!channel.guild || channel.isThread()) return;
  const { guild } = channel;
  const children = [...parents.entries()].filter(([, parentId]) => parentId === channel.id).map(([id]) => id);
  parents.delete(channel.id);
  const cfg = config(guild.id);
  if (!isActive(cfg, 'kanal')) return;
  const entry = await findEntry(guild, Audit.ChannelDelete, channel.id);

  await handleViolation(guild, cfg, {
    module: 'kanal',
    entry,
    title: 'İzinsiz kanal silme',
    detail: `#${channel.name} (${channel.id}) silindi, aynı ayarlarla yeniden oluşturuluyor.`,
    revert: async () => {
      const data = {
        name: channel.name,
        type: channel.type,
        parent: channel.parentId,
        position: channel.rawPosition,
        permissionOverwrites: channel.permissionOverwrites.cache.map((o) => ({ id: o.id, type: o.type, allow: o.allow, deny: o.deny })),
        reason: 'Guard: silinen kanal geri yüklendi',
      };
      if (channel.isVoiceBased()) Object.assign(data, { bitrate: channel.bitrate, userLimit: channel.userLimit });
      else if (channel.isTextBased()) Object.assign(data, { topic: channel.topic, nsfw: channel.nsfw, rateLimitPerUser: channel.rateLimitPerUser });
      const restored = await guild.channels.create(data);
      parents.set(restored.id, restored.parentId);
      for (const childId of children) {
        const child = guild.channels.cache.get(childId);
        if (child) await child.setParent(restored.id).catch(() => {});
      }
    },
  });
}

/* ------------------------------------------------------------------ */
/* Roller ve yetkiler                                                  */
/* ------------------------------------------------------------------ */

async function onRoleCreate(role) {
  if (role.managed) return;
  const cfg = config(role.guild.id);
  if (!isActive(cfg, 'rol')) return;
  const entry = await findEntry(role.guild, Audit.RoleCreate, role.id);
  await handleViolation(role.guild, cfg, {
    module: 'rol',
    entry,
    title: 'İzinsiz rol oluşturma',
    detail: `@${role.name} (${role.id})`,
    revert: () => role.delete('Guard: izinsiz rol'),
  });
}

async function onRoleDelete(role) {
  if (role.managed) return;
  const { guild } = role;
  const cfg = config(guild.id);
  if (!isActive(cfg, 'rol')) return;
  // Silinmeden önceki üyeler (discord.js üye kaydındaki rol id listesi).
  const memberIds = guild.members.cache.filter((m) => m._roles?.includes(role.id)).map((m) => m.id);
  const entry = await findEntry(guild, Audit.RoleDelete, role.id);
  await handleViolation(guild, cfg, {
    module: 'rol',
    entry,
    title: 'İzinsiz rol silme',
    detail: `@${role.name} (${role.id}) silindi, yeniden oluşturuluyor (${memberIds.length} üye).`,
    revert: async () => {
      const restored = await guild.roles.create({
        name: role.name,
        color: role.color,
        hoist: role.hoist,
        mentionable: role.mentionable,
        permissions: role.permissions,
        reason: 'Guard: silinen rol geri yüklendi',
      });
      await restored.setPosition(role.rawPosition).catch(() => {});
      for (const id of memberIds) {
        const member = guild.members.cache.get(id);
        if (member) await member.roles.add(restored, 'Guard: rol geri yüklendi').catch(() => {});
      }
    },
  });
}

async function onRoleUpdate(oldRole, newRole) {
  const { guild } = newRole;
  const cfg = config(guild.id);
  if (!isActive(cfg, 'yetki')) return;
  // Yeni eklenen yetkiler arasında tehlikeli olan var mı?
  const added = new PermissionsBitField(newRole.permissions.bitfield & ~oldRole.permissions.bitfield);
  if (!added.any(DANGEROUS)) return;
  const entry = await findEntry(guild, Audit.RoleUpdate, newRole.id);
  await handleViolation(guild, cfg, {
    module: 'yetki',
    entry,
    title: 'İzinsiz rol yetkisi artırma',
    detail: `@${newRole.name}: ${added.toArray().join(', ')}`,
    revert: () => newRole.setPermissions(oldRole.permissions, 'Guard: yetki geri alındı'),
  });
}

async function onMemberUpdate(oldMember, newMember) {
  if (oldMember.partial) return;
  const { guild } = newMember;
  const cfg = config(guild.id);
  if (!isActive(cfg, 'yetki')) return;
  const dangerous = newMember.roles.cache.filter((r) => !oldMember.roles.cache.has(r.id) && !r.managed && r.permissions.any(DANGEROUS));
  if (!dangerous.size) return;
  const entry = await findEntry(guild, Audit.MemberRoleUpdate, newMember.id);
  await handleViolation(guild, cfg, {
    module: 'yetki',
    entry,
    title: 'İzinsiz yetkili rol verme',
    detail: `${newMember} kullanıcısına verilen rol(ler): ${dangerous.map((r) => r.name).join(', ')}`,
    revert: () => newMember.roles.remove(dangerous, 'Guard: yetkili rol geri alındı'),
  });
}

/* ------------------------------------------------------------------ */
/* Bot, webhook, sunucu ayarı                                          */
/* ------------------------------------------------------------------ */

async function onWebhooksUpdate(channel) {
  const { guild } = channel;
  if (!guild) return;
  const cfg = config(guild.id);
  if (!isActive(cfg, 'webhook')) return;
  const entry = await findEntry(guild, Audit.WebhookCreate, null, 2);
  await handleViolation(guild, cfg, {
    module: 'webhook',
    entry,
    title: 'İzinsiz webhook oluşturma',
    detail: `${channel} kanalında webhook (${entry?.targetId})`,
    revert: async () => {
      const hooks = await guild.fetchWebhooks();
      await hooks.get(entry.targetId)?.delete('Guard: izinsiz webhook');
    },
  });
}

async function onGuildUpdate(oldGuild, newGuild) {
  const cfg = config(newGuild.id);
  if (!isActive(cfg, 'sunucu')) return;
  const nameChanged = oldGuild.name !== newGuild.name;
  const iconChanged = oldGuild.icon !== newGuild.icon;
  if (!nameChanged && !iconChanged) return;
  const entry = await findEntry(newGuild, Audit.GuildUpdate, null, 3);
  await handleViolation(newGuild, cfg, {
    module: 'sunucu',
    entry,
    title: 'İzinsiz sunucu ayarı değişikliği',
    detail: [nameChanged && `Ad: ${oldGuild.name} → ${newGuild.name}`, iconChanged && 'Sunucu simgesi değiştirildi'].filter(Boolean).join('\n'),
    revert: async () => {
      if (nameChanged) await newGuild.setName(oldGuild.name, 'Guard: ad geri alındı');
      if (iconChanged) await newGuild.setIcon(oldGuild.iconURL({ extension: 'png', size: 1024 }), 'Guard: simge geri alındı');
    },
  });
}

/* ------------------------------------------------------------------ */
/* Toplu ban / kick limiti                                             */
/* ------------------------------------------------------------------ */

const actions = new Map(); // "guild:executor" -> [zaman damgaları]

async function countAction(guild, cfg, entry, label) {
  if (!isActive(cfg, 'banlimit') || !entry?.executorId || isTrusted(guild, cfg, entry.executorId)) return;
  const key = `${guild.id}:${entry.executorId}`;
  const now = Date.now();
  const list = (actions.get(key) ?? []).filter((t) => now - t < cfg.limit.seconds * 1000);
  list.push(now);
  actions.set(key, list);
  if (list.length < cfg.limit.count) return;
  actions.delete(key);
  const outcome = await punish(guild, cfg, entry.executorId, 'Toplu ban/kick');
  await report(guild, {
    title: 'Toplu ban/kick tespit edildi',
    executorId: entry.executorId,
    detail: `${cfg.limit.seconds} sn içinde ${list.length} ${label}. Limit: ${cfg.limit.count}`,
    outcome,
  });
}

async function onBanAdd(ban) {
  const cfg = config(ban.guild.id);
  if (!isActive(cfg, 'banlimit')) return;
  await countAction(ban.guild, cfg, await findEntry(ban.guild, Audit.MemberBanAdd, ban.user.id, 3), 'yasaklama');
}

async function onMemberRemove(member) {
  const cfg = config(member.guild.id);
  if (!isActive(cfg, 'banlimit')) return;
  const entry = await findEntry(member.guild, Audit.MemberKick, member.id, 2);
  if (entry) await countAction(member.guild, cfg, entry, 'atma');
}

/* ------------------------------------------------------------------ */
/* Yeni üyeler: bot ekleme, raid, hesap yaşı                           */
/* ------------------------------------------------------------------ */

const joins = new Map(); // guildId -> [{ id, at }]

/** Üyenin guard kuralları yüzünden sunucuya alınmayacağını söyler ('raid' | 'yas' | null). */
function blockReason(member) {
  const cfg = config(member.guild.id);
  if (!cfg.enabled || member.user.bot) return null;
  if (cfg.raid.active) return 'raid';
  const ageDays = (Date.now() - member.user.createdTimestamp) / 86_400_000;
  if (cfg.raid.minAgeDays > 0 && ageDays < cfg.raid.minAgeDays) return 'yas';
  return null;
}

async function onMemberAdd(member) {
  const { guild } = member;
  const cfg = config(guild.id);
  if (!cfg.enabled) return;

  if (member.user.bot) {
    if (!cfg.modules.bot) return;
    const entry = await findEntry(guild, Audit.BotAdd, member.id, 3);
    await handleViolation(guild, cfg, {
      module: 'bot',
      entry,
      title: 'İzinsiz bot ekleme',
      detail: `${member.user.tag} (${member.id})`,
      revert: () => member.kick('Guard: izinsiz bot'),
    });
    return;
  }

  const dm = (text) =>
    member.send({ embeds: [ui.panel({ category: guild.name, title: 'Sunucuya katılım engellendi', description: text, color: colors.warn })] }).catch(() => {});

  if (cfg.raid.active) {
    await dm('Sunucu koruma modunda. Yeni üye kabul edilmiyor. Daha sonra tekrar dene.');
    await member.kick('Guard: raid modu').catch(() => {});
    return;
  }

  const ageDays = (Date.now() - member.user.createdTimestamp) / 86_400_000;
  if (cfg.raid.minAgeDays > 0 && ageDays < cfg.raid.minAgeDays) {
    await dm(`Hesap çok yeni. En az ${cfg.raid.minAgeDays} günlük olmalı.`);
    await member.kick('Guard: hesap yaşı').catch(() => {});
    await report(guild, { title: 'Yeni hesap engellendi', executorId: member.id, detail: `Hesap yaşı: ${ageDays.toFixed(1)} gün`, outcome: 'Sunucudan atıldı' });
    return;
  }

  if (cfg.raid.threshold > 0) {
    const now = Date.now();
    const list = (joins.get(guild.id) ?? []).filter((j) => now - j.at < cfg.raid.seconds * 1000);
    list.push({ id: member.id, at: now });
    joins.set(guild.id, list);
    if (list.length >= cfg.raid.threshold) {
      joins.delete(guild.id);
      await activateRaidMode(guild, `${cfg.raid.seconds} sn içinde ${list.length} katılım`, list.map((j) => j.id));
    }
  }
}

async function activateRaidMode(guild, reason, kickIds = []) {
  const cfg = config(guild.id);
  cfg.raid.active = true;
  cfg.raid.until = Date.now() + RAID_MODE_MS;
  store.save();
  for (const id of kickIds) await guild.members.cache.get(id)?.kick('Guard: raid tespit edildi').catch(() => {});
  const g = store.guild(guild.id);
  await sendLog(
    guild,
    ui.panel({
      category: 'Guard',
      title: 'Raid modu etkinleştirildi',
      color: colors.error,
      description: `${reason}\nYeni üyeler <t:${unix(cfg.raid.until)}:R> tarihine kadar kabul edilmeyecek. Erken kapatmak için \`/guard raid-modu\`.`,
      fields: kickIds.length ? [{ name: 'Atılan hesaplar', value: String(kickIds.length), inline: true }] : [],
      timestamp: true,
    }),
    g.settings.guardLogChannel ?? g.settings.logChannel,
  );
}

async function deactivateRaidMode(guild, text = 'Süre doldu, yeni üyeler tekrar kabul ediliyor.') {
  const cfg = config(guild.id);
  cfg.raid.active = false;
  cfg.raid.until = 0;
  store.save();
  const g = store.guild(guild.id);
  await sendLog(guild, ui.panel({ category: 'Guard', title: 'Raid modu kapandı', description: text, color: colors.success, timestamp: true }), g.settings.guardLogChannel ?? g.settings.logChannel);
}

async function tick(client) {
  for (const guild of client.guilds.cache.values()) {
    const cfg = config(guild.id);
    if (cfg.raid.active && cfg.raid.until <= Date.now()) await deactivateRaidMode(guild);
  }
}

module.exports = {
  MODULES,
  PUNISHMENTS,
  DANGEROUS,
  RAID_MODE_MS,
  config,
  isTrusted,
  trustAdminRoles,
  untrustedRolesAbove,
  seed,
  trackChannel,
  blockReason,
  activateRaidMode,
  deactivateRaidMode,
  tick,
  onChannelCreate,
  onChannelDelete,
  onRoleCreate,
  onRoleDelete,
  onRoleUpdate,
  onMemberUpdate,
  onWebhooksUpdate,
  onGuildUpdate,
  onBanAdd,
  onMemberRemove,
  onMemberAdd,
};
