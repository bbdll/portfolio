const { ActivityType, Events, PermissionFlagsBits } = require('discord.js');
const config = require('../config');
const { commandBody } = require('../handler');
const ui = require('../utils/ui');
const j2c = require('../features/j2c');
const scheduler = require('../features/scheduler');
const cards = require('../utils/cards');
const guard = require('../features/guard');

/** Profil fotoğrafı / banner yoksa marka görsellerini üretip ayarlar (varsa dokunmaz; Discord sınırlarını zorlamaz). */
async function applyBrand(client) {
  if (!config.brand.auto || !cards.available()) return;
  try {
    const me = await client.user.fetch(true);
    if (!me.avatar) {
      await client.user.setAvatar(cards.logo(512));
      console.log('[marka] profil fotoğrafı ayarlandı');
    }
    if (!me.banner) {
      await client.user.setBanner(cards.brandBanner({ name: client.user.displayName, tagline: config.brand.tagline }));
      console.log('[marka] banner ayarlandı');
    }
  } catch (err) {
    console.warn('[marka] görseller ayarlanamadı:', err.message);
  }
}

/** Açılışta sunucu başına kısa sağlık kontrolü: eksik yetki, rol sırası, kapalı özellikler terminale yazılır. */
function healthCheck(client) {
  for (const guild of client.guilds.cache.values()) {
    const me = guild.members.me;
    const notes = [];
    if (!me?.permissions.has(PermissionFlagsBits.Administrator)) notes.push('Yönetici yetkisi yok (guard, kurulum ve ses kanalları için gerekli)');
    const cfg = guard.config(guild.id);
    if (cfg.enabled && me) {
      const above = guard.untrustedRolesAbove(guild);
      if (above.length) notes.push(`bot rolünün üstünde güvenli listede olmayan roller var: ${above.map((r) => r.name).join(', ')}`);
    }
    if (!config.ai.apiKey) notes.push('Sohbet API anahtarı boş, /sohbet kapalı');
    else notes.push(`sohbet: ${config.ai.provider} / ${config.ai.model}`);
    console.log(`[kontrol] ${guild.name}: guard ${cfg.enabled ? 'açık' : 'kapalı'}${notes.length ? `\n  - ${notes.join('\n  - ')}` : ', her şey yolunda'}`);
  }
}

module.exports = {
  name: Events.ClientReady,
  once: true,
  async execute(client) {
    ui.setBrand(client.user);
    client.user.setPresence({
      activities: [{ name: '5v5 • /yardim', type: ActivityType.Competing }],
      status: 'online',
    });

    const body = commandBody(client.commands, Boolean(config.guildId));
    try {
      await client.application.commands.set(body, config.guildId ?? undefined);
      if (config.guildId) {
        for (const command of client.commands.values()) if (command.global) await client.application.commands.create(command.data.toJSON());
      }
      console.log(`[hazır] ${client.user.tag} • ${body.length} komut ${config.guildId ? 'sunucuya' : 'global olarak'} kaydedildi • ${client.guilds.cache.size} sunucu`);
    } catch (err) {
      console.error('[hazır] komutlar kaydedilemedi:', err.message);
    }

    try {
      healthCheck(client);
    } catch (err) {
      console.warn('[kontrol] yapılamadı:', err.message);
    }
    await j2c.cleanupOnStart(client);
    await applyBrand(client);
    scheduler.start(client);
  },
};
