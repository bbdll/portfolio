const { SlashCommandBuilder, PermissionFlagsBits: P, ChannelType } = require('discord.js');
const store = require('../utils/store');
const { say } = require('../utils/helpers');
const { guildId } = require('../config');
const { stars, shop, safeRole } = require('../features/stars');
const { guide } = require('../features/wish-guide');
const running = new Set();

async function configure(i) {
  const target = guildId;
  const guild = i.guild;
  if (i.user.id !== guild.ownerId || guild.id !== target) return say(i, 'Kurulumu yalnızca hedef sunucunun sahibi yapabilir.');
  if (running.has(target)) return say(i, 'Kurulum devam ediyor.');
  const g = store.guild(target);
  const sub = i.options.getSubcommand();
  if (sub === 'durdur') {
    if (g.settings.sush) g.settings.sush.active = false;
    delete g.wishOffers;
    delete g.starDrop;
    delete g.spiritDrop;
    store.flush();
    return say(i, 'Etkinlikler durdu. Roller, albümler ve bakiyeler korundu.');
  }
  const isGuide = sub === 'rehber';
  if (isGuide && !g.settings.sush?.active) return say(i, 'Önce /dilek-kur baslat ile marketi kur.');
  const payload = isGuide ? guide(i, g) : null;
  if (payload?.error) return say(i, payload.error);
  const market = isGuide ? i.options.getChannel('kanal') : i.options.getChannel('market', true);
  if (!market) return say(i, payload);
  const chat = isGuide ? null : i.options.getChannel('sohbet', true);
  const me = guild.members.me;
  if (!isGuide && !me.permissions.has(P.ManageRoles)) return say(i, 'Botun Rolleri Yönet yetkisi gerekiyor.');
  if ([chat, market].filter(Boolean).some(c => c.guildId !== target || c.type !== ChannelType.GuildText || !c.permissionsFor(me)?.has([P.ViewChannel, P.SendMessages, P.ReadMessageHistory, P.EmbedLinks]))) {
    return say(i, 'Bot seçilen kanallarda mesajları okuyabilmeli ve embed gönderebilmeli.');
  }
  running.add(target);
  try {
    await i.deferReply({ flags: 64 });
    const invite = await i.client.fetchInvite('sush');
    if (invite.guild?.id !== target) return i.editReply('discord.gg/sush bu sunucuya ait değil. Değişiklik yapılmadı.');
    const s = g.settings.sush ??= { active: false, roles: {}, channels: {} };
    const key = isGuide ? 'guide' : 'panel';
    const channelKey = isGuide ? 'guide' : 'market';
    if (s[key] && s.channels[channelKey] !== market.id && guild.channels.cache.has(s.channels[channelKey])) {
      return i.editReply(`Mevcut panel <#${s.channels[channelKey]}> kanalında. Güncellemek için aynı kanalı seç.`);
    }
    let panel;
    if (s[key] && s.channels[channelKey] === market.id) {
      try { panel = await market.messages.fetch(s[key]); }
      catch (error) { if (error.code !== 10008) throw error; }
      if (panel && panel.author.id !== me.id) return i.editReply('Kayıtlı panel bu bota ait değil.');
    }
    if (isGuide) {
      const message = panel ? await panel.edit(payload) : await market.send(payload);
      s.guide = message.id;
      s.channels.guide = market.id;
      store.flush();
      return i.editReply(`Rehber ${panel ? 'güncellendi' : 'yayımlandı'}: <#${market.id}>.`);
    }
    await guild.roles.fetch();
    await guild.channels.fetch();
    s.active = false;
    store.flush();
    // Bir rolde sorun varsa diğerlerinin adını da değiştirmeden dur.
    for (const [id, star] of stars.entries()) {
      const role = guild.roles.cache.get(s.roles[id]);
      if (role && !safeRole(guild, role, id) && !(star.legacyName && safeRole(guild, role, id, true))) {
        return i.editReply(`${star.name} rolü değişmiş veya botun üstünde. Rolü kontrol edip tekrar dene.`);
      }
    }
    for (const [id, star] of stars.entries()) {
      let role = guild.roles.cache.get(s.roles[id]);
      if (!role) {
        role = await guild.roles.create({ name: star.name, colors: { primaryColor: star.color }, permissions: 0n, mentionable: false, hoist: false, reason: 'Sush • dilek rengi' });
        s.roles[id] = role.id;
        store.flush();
      }
      if (star.legacyName && safeRole(guild, role, id, true)) {
        role = await role.setName(star.name, 'Sush • kayıtlı dilek rolü adı güncellendi');
      }
      if (!safeRole(guild, role, id)) return i.editReply(`${star.name} rolü değişmiş veya botun üstünde. Rolü kontrol edip tekrar dene.`);
    }
    const msg = panel ? await panel.edit(shop(g)) : await market.send(shop(g));
    s.channels = { ...s.channels, chat: chat.id, market: market.id };
    s.panel = msg.id;
    s.openedAt = Date.now();
    s.active = true;
    store.flush();
    return i.editReply(`${stars.length} renk hazır. Market: <#${market.id}>. Yeni üyeler ve yıldızlar: <#${chat.id}>.`);
  } catch (err) {
    console.warn('[dilek-kur]', err.code ?? err.name);
    return i.editReply('Kurulum tamamlanamadı. Daveti, bot izinlerini ve rol sırasını kontrol et. Yeniden çalıştırabilirsin.');
  } finally { running.delete(target); }
}

module.exports = {
  category: 'Kurulum',
  data: new SlashCommandBuilder().setName('dilek-kur').setDescription('Sush yıldız etkinliklerini yönet').setDefaultMemberPermissions(P.Administrator)
    .addSubcommand(s => s.setName('baslat').setDescription(`${stars.length} yetkisiz renk rolü oluştur ve market panelini kur`)
      .addChannelOption(o => o.setName('sohbet').setDescription('Yıldızların ve yeni üyelerin duyurulacağı kanal').addChannelTypes(ChannelType.GuildText).setRequired(true))
      .addChannelOption(o => o.setName('market').setDescription('Dilek dükkânının kanalı').addChannelTypes(ChannelType.GuildText).setRequired(true)))
    .addSubcommand(s => s.setName('rehber').setDescription('Kural ve ayrıcalık paneli. Kanal seçmezsen yalnızca sen görürsün.')
      .addChannelOption(o => o.setName('kanal').setDescription('Rehberin yayımlanacağı kanal').addChannelTypes(ChannelType.GuildText))
      .addStringOption(o => o.setName('instagram').setDescription('Instagram kullanıcı adı, boşsa gösterilmez').setMaxLength(31))
      .addStringOption(o => o.setName('tiktok').setDescription('TikTok kullanıcı adı, boşsa gösterilmez').setMaxLength(25)))
    .addSubcommand(s => s.setName('durdur').setDescription('Kayıtları koruyarak dilek sistemini durdur')),
  execute: configure,
};
