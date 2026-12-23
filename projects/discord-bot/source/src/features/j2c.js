/**
 * Join-to-Create (J2C): "Oda Oluştur" kanalına giren kişiye kendi ses kanalı açılır, oda boşalınca silinir.
 * Kanalın kendi sohbetinde sahibe özel kontrol paneli bulunur.
 */
const {
  ActionRowBuilder,
  ButtonBuilder,
  ButtonStyle,
  ChannelType,
  ModalBuilder,
  PermissionFlagsBits: P,
  TextInputBuilder,
  TextInputStyle,
  UserSelectMenuBuilder,
} = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const access = require('./access-policy');
const { EPHEMERAL, fail, fillTemplate, ok, say } = require('../utils/helpers');

const cooldowns = new Map();
const COOLDOWN_MS = 3000;
const OWNER_PERMS = { ViewChannel: true, Connect: true, Speak: true, Stream: true };

const isLocked = (channel) => channel.permissionOverwrites.cache.get(channel.guild.id)?.deny.has(P.Connect) ?? false;
const isHidden = (channel) => channel.permissionOverwrites.cache.get(channel.guild.id)?.deny.has(P.ViewChannel) ?? false;

function panelPayload(channel, ownerId) {
  const locked = isLocked(channel);
  const hidden = isHidden(channel);
  const embed = ui.panel({
    category: 'Özel Oda',
    title: 'Kontrol Paneli',
    description: ui.subtext('Yalnızca oda sahibi kullanır. Ad, limit, kilit ve görünürlük sonraki oda için hatırlanır.'),
    fields: [
      { name: 'Sahip', value: `<@${ownerId}>`, inline: true },
      { name: 'Erişim', value: locked ? 'Kilitli' : 'Açık', inline: true },
      { name: 'Görünürlük', value: hidden ? 'Gizli' : 'Herkese görünür', inline: true },
      { name: 'Kullanıcı limiti', value: channel.userLimit ? String(channel.userLimit) : 'Sınırsız', inline: true },
    ],
  });
  const row1 = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId('j:lock').setLabel(locked ? 'Kilidi Aç' : 'Kilitle').setStyle(locked ? ButtonStyle.Success : ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:hide').setLabel(hidden ? 'Göster' : 'Gizle').setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:limit').setLabel('Limit').setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:name').setLabel('İsim').setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:claim').setLabel('Sahiplen').setStyle(ButtonStyle.Primary),
  );
  const row2 = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId('j:kick').setLabel('Odadan At').setStyle(ButtonStyle.Danger),
    new ButtonBuilder().setCustomId('j:allow').setLabel('İzin Ver').setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:transfer').setLabel('Sahipliği Devret').setStyle(ButtonStyle.Secondary),
    new ButtonBuilder().setCustomId('j:forget').setLabel('Kayıtlı Ayarları Sil').setStyle(ButtonStyle.Secondary),
  );
  return { embeds: [embed], components: [row1, row2] };
}

const note = (text) => ({ embeds: [ui.info(text)] });
const DEFAULT_TEMPLATE = '🔊 {user}';

/** Oda sahibinin kalıcı tercihlerini günceller (bir sonraki odası için hatırlanır). */
function savePrefs(guildId, ownerId, patch) {
  const prefs = (store.guild(guildId).j2cPrefs[ownerId] ??= {});
  Object.assign(prefs, patch);
  store.save();
}

/** Panel mesajını (varsa) güncel hâle getirir. */
async function refreshPanel(channel, room) {
  const messages = await channel.messages.fetch({ limit: 20 }).catch(() => null);
  const panel = messages?.find((msg) => msg.author.id === channel.client.user.id && msg.components.length && msg.embeds[0]?.author?.name === 'Özel Oda');
  if (panel) await panel.edit(panelPayload(channel, room.ownerId)).catch(() => {});
}

async function createRoom(state) {
  const { guild, member } = state;
  const g = store.guild(guild.id);
  const creator = g.j2cCreators[state.channelId];
  if (!creator || member.user.bot) return;

  const last = cooldowns.get(member.id) ?? 0;
  if (Date.now() - last < COOLDOWN_MS) {
    // Art arda oda açmayı denemesin diye kanaldan çıkar.
    return member.voice.disconnect('J2C bekleme süresi').catch(() => {});
  }
  cooldowns.set(member.id, Date.now());

  const parent = creator.categoryId ?? state.channel.parentId;
  const prefs = g.j2cPrefs[member.id] ?? {};
  const name = prefs.name ?? fillTemplate(creator.template ?? DEFAULT_TEMPLATE, { user: member.displayName });
  const overwrites = [{ id: member.id, allow: [P.ViewChannel, P.Connect, P.Speak, P.Stream] }];
  const denied = [prefs.locked && P.Connect, prefs.hidden && P.ViewChannel].filter(Boolean);
  if (denied.length) overwrites.push({ id: guild.id, deny: denied });

  let channel;
  try {
    channel = await guild.channels.create({
      name: name.slice(0, 100),
      type: ChannelType.GuildVoice,
      parent,
      userLimit: prefs.limit ?? creator.limit ?? 0,
      bitrate: Math.min(creator.bitrate ?? 64000, guild.maximumBitrate),
      permissionOverwrites: overwrites,
      reason: `J2C: ${member.user.tag}`,
    });
  } catch (err) {
    console.error('[j2c] oda açılamadı:', err.message);
    return;
  }

  g.j2cRooms[channel.id] = { ownerId: member.id, createdAt: Date.now() };
  store.save();

  try {
    await member.voice.setChannel(channel);
  } catch {
    // Kullanıcı bu arada kanaldan çıkmış.
    delete g.j2cRooms[channel.id];
    store.save();
    return channel.delete('J2C: kullanıcı ayrıldı').catch(() => {});
  }
  await channel.send({ content: `<@${member.id}>`, ...panelPayload(channel, member.id), allowedMentions: { users: [member.id] } }).catch(() => {});
}

async function leaveRoom(state) {
  const g = store.guild(state.guild.id);
  const room = g.j2cRooms[state.channelId];
  const channel = state.channel;
  if (!room || !channel) return;

  const humans = channel.members.filter((m) => !m.user.bot);
  if (humans.size === 0) {
    delete g.j2cRooms[channel.id];
    store.save();
    return channel.delete('J2C: oda boşaldı').catch(() => {});
  }
  if (room.ownerId === state.id && !humans.has(room.ownerId)) {
    const next = humans.first();
    room.ownerId = next.id;
    store.save();
    await channel.permissionOverwrites.edit(next.id, OWNER_PERMS).catch(() => {});
    await channel.send(note(`Oda sahibi ayrıldı. Yeni sahip: <@${next.id}>`)).catch(() => {});
    await refreshPanel(channel, room);
  }
}

async function onVoiceStateUpdate(oldState, newState) {
  if (oldState.channelId === newState.channelId) return;
  const g = store.guild(newState.guild.id);
  if (oldState.channelId && g.j2cRooms[oldState.channelId]) await leaveRoom(oldState);
  if (newState.channelId && await access.enforceVoice(newState, oldState)) return;
  if (newState.channelId && g.j2cCreators[newState.channelId]) await createRoom(newState);
}

/** Bot açılırken: silinmiş / boş kalmış odaları temizle. */
async function cleanupOnStart(client) {
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    for (const id of Object.keys(g.j2cRooms)) {
      const channel = guild.channels.cache.get(id);
      if (!channel) delete g.j2cRooms[id];
      else if (channel.members.filter((m) => !m.user.bot).size === 0) {
        delete g.j2cRooms[id];
        await channel.delete('J2C: temizlik').catch(() => {});
      }
    }
    for (const id of Object.keys(g.j2cCreators)) if (!guild.channels.cache.has(id)) delete g.j2cCreators[id];
  }
  store.save();
}

/* ------------------------------------------------------------------ */
/* Panel etkileşimleri                                                 */
/* ------------------------------------------------------------------ */

function context(interaction) {
  const g = store.guild(interaction.guildId);
  const channel = interaction.channel;
  const room = channel && g.j2cRooms[channel.id];
  return { g, channel, room };
}

const ownerOnly = (interaction, room) => {
  if (access.canManageRoom(interaction, room)) return true;
  say(interaction, fail('Bunu sadece oda sahibi yapabilir kanka.'));
  return false;
};

/** Seçim menüsü yanıtını (ephemeral mesajı) embed ile günceller. */
const closeSelect = (interaction, embed) => interaction.update({ content: '', embeds: [embed], components: [] });

function userSelect(customId, text) {
  return {
    embeds: [ui.info(text)],
    components: [new ActionRowBuilder().addComponents(new UserSelectMenuBuilder().setCustomId(customId).setPlaceholder('Kullanıcı seçin').setMaxValues(1))],
    flags: EPHEMERAL,
  };
}

function modal(customId, title, label, placeholder) {
  return new ModalBuilder()
    .setCustomId(customId)
    .setTitle(title)
    .addComponents(
      new ActionRowBuilder().addComponents(
        new TextInputBuilder().setCustomId('value').setLabel(label).setPlaceholder(placeholder).setStyle(TextInputStyle.Short).setRequired(true).setMaxLength(100),
      ),
    );
}

async function onButton(interaction, [action]) {
  const { channel, room } = context(interaction);
  if (!room) return say(interaction, fail('Bu bir özel oda değil ya da oda artık yok.'));

  if (action === 'claim') {
    if (channel.members.has(room.ownerId)) return say(interaction, fail('Oda sahibi hâlâ içeride, sahiplenemezsin.'));
    if (!channel.members.has(interaction.user.id)) return say(interaction, fail('Sahiplenmek için odada ol.'));
    room.ownerId = interaction.user.id;
    store.save();
    await channel.permissionOverwrites.edit(interaction.user.id, OWNER_PERMS).catch(() => {});
    await interaction.update(panelPayload(channel, room.ownerId));
    return channel.send({ ...note(`Yeni oda sahibi: <@${interaction.user.id}>`) }).catch(() => {});
  }

  if (!ownerOnly(interaction, room)) return;

  switch (action) {
    case 'lock': {
      const lock = !isLocked(channel);
      await channel.permissionOverwrites.edit(channel.guild.id, { Connect: lock ? false : null });
      savePrefs(interaction.guildId, room.ownerId, { locked: lock });
      return interaction.update(panelPayload(channel, room.ownerId));
    }
    case 'hide': {
      const hide = !isHidden(channel);
      await channel.permissionOverwrites.edit(channel.guild.id, { ViewChannel: hide ? false : null });
      savePrefs(interaction.guildId, room.ownerId, { hidden: hide });
      return interaction.update(panelPayload(channel, room.ownerId));
    }
    case 'forget':
      delete store.guild(interaction.guildId).j2cPrefs[room.ownerId];
      store.save();
      return say(interaction, ok('Kayıtlı oda ayarların silindi. Sonraki oda varsayılan ayarlarla açılır.'));
    case 'limit':
      return interaction.showModal(modal('j:limitm', 'Kullanıcı Limiti', 'Limit (0 = sınırsız, en fazla 99)', '5'));
    case 'name':
      return interaction.showModal(modal('j:namem', 'Oda İsmi', 'Yeni isim', 'Benim odam'));
    case 'kick':
      return interaction.reply(userSelect('j:kicks', 'Odadan atılacak kişiyi seç. Tekrar giremez.'));
    case 'allow':
      return interaction.reply(userSelect('j:allows', 'Kilitli ya da gizli odaya alınacak kişiyi seç.'));
    case 'transfer':
      return interaction.reply(userSelect('j:transfers', 'Sahipliği devredeceğin kişiyi seç. Odada olmalı.'));
  }
}

async function onSelect(interaction, [action]) {
  const { channel, room } = context(interaction);
  if (!room) return closeSelect(interaction, fail('Oda artık yok.'));
  if (!access.canManageRoom(interaction, room)) {
    return closeSelect(interaction, fail('Bunu sadece oda sahibi yapabilir kanka.'));
  }
  const targetUser = interaction.users.first();
  if (!targetUser) return closeSelect(interaction, fail('Kullanıcı bulunamadı.'));
  // interaction.members önbellekte yoksa ham API nesnesi döner; GuildMember'ı kendimiz alıyoruz.
  const target = interaction.guild.members.cache.get(targetUser.id) ?? (await interaction.guild.members.fetch(targetUser.id).catch(() => null));

  if (action === 'kicks') {
    if (targetUser.id === room.ownerId) return closeSelect(interaction, fail('Oda sahibini kendi odasından atamazsın.'));
    await channel.permissionOverwrites.edit(targetUser.id, { Connect: false }).catch(() => {});
    if (target?.voice.channelId === channel.id) await target.voice.disconnect('J2C: odadan atıldı').catch(() => {});
    return closeSelect(interaction, ok(`${targetUser} odadan uçtu, bir daha giremez.\n${ui.subtext('Geri almak için İzin Ver.')}`));
  }
  if (action === 'allows') {
    await channel.permissionOverwrites.edit(targetUser.id, { ViewChannel: true, Connect: true }).catch(() => {});
    return closeSelect(interaction, ok(`${targetUser} artık odaya girebilir.`));
  }
  if (action === 'transfers') {
    if (targetUser.bot || !channel.members.has(targetUser.id)) return closeSelect(interaction, fail('Seçilen kişi odada olmalı.'));
    room.ownerId = targetUser.id;
    store.save();
    await channel.permissionOverwrites.edit(targetUser.id, OWNER_PERMS).catch(() => {});
    await refreshPanel(channel, room);
    await channel.send(note(`Oda sahipliği <@${targetUser.id}> kişisine devredildi.`)).catch(() => {});
    return closeSelect(interaction, ok('Oda artık onun.'));
  }
}

async function onModal(interaction, [action]) {
  const { channel, room } = context(interaction);
  if (!room) return say(interaction, fail('Oda artık yok.'));
  if (!ownerOnly(interaction, room)) return;
  const value = interaction.fields.getTextInputValue('value').trim();

  if (action === 'limitm') {
    const limit = Number(value);
    if (!Number.isInteger(limit) || limit < 0 || limit > 99) return say(interaction, fail('0 ile 99 arasında bir sayı girin.'));
    await channel.setUserLimit(limit);
    savePrefs(interaction.guildId, room.ownerId, { limit });
    await say(interaction, ok(limit ? `Limit **${limit}** oldu.` : 'Limit kalktı, gelen gelsin.'));
  } else if (action === 'namem') {
    await channel.setName(value.slice(0, 100));
    savePrefs(interaction.guildId, room.ownerId, { name: value.slice(0, 100) });
    await say(interaction, ok(`Odanın adı artık **${value}**.`));
  }
  await refreshPanel(channel, room);
}

module.exports = {
  prefix: 'j',
  onVoiceStateUpdate,
  cleanupOnStart,
  button: onButton,
  select: onSelect,
  modal: onModal,
};
