const {
  ActionRowBuilder,
  AttachmentBuilder,
  ButtonBuilder,
  ButtonStyle,
  ChannelType,
  ModalBuilder,
  PermissionFlagsBits: P,
  TextInputBuilder,
  TextInputStyle,
} = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const cards = require('../utils/cards');
const { colors } = require('../config');
const { EPHEMERAL, fail, formatDuration, say, sendLog, sleep, unix } = require('../utils/helpers');

const pad = (n) => String(n).padStart(4, '0');
const MEMBER_PERMS = [P.ViewChannel, P.SendMessages, P.ReadMessageHistory, P.AttachFiles, P.EmbedLinks];

function isStaff(interaction, settings) {
  return Boolean(
    (settings.ticketRole && interaction.member.roles.cache.has(settings.ticketRole)) || interaction.memberPermissions.has(P.ManageChannels),
  );
}

function ticketOf(g, channelId) {
  return g.tickets[channelId];
}

function renderTicket(t) {
  const embed = ui.panel({
    category: 'Destek talebi',
    title: `#${pad(t.number)}  ${t.subject}`,
    description: t.description,
    fields: [
      { name: 'Talep sahibi', value: `<@${t.ownerId}>`, inline: true },
      { name: 'Oluşturulma', value: `<t:${unix(t.createdAt)}:R>`, inline: true },
      { name: 'İlgilenen yetkili', value: t.claimedBy ? `<@${t.claimedBy}>` : 'Henüz atanmadı', inline: true },
    ],
  });
  const row = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId('t:claim').setLabel('Üstlen').setStyle(ButtonStyle.Success).setDisabled(Boolean(t.claimedBy)),
    new ButtonBuilder().setCustomId('t:close').setLabel('Talebi Kapat').setStyle(ButtonStyle.Danger),
  );
  return { embeds: [embed], components: [row] };
}

const DEFAULT_PANEL_TEXT =
  'Butonla talep aç. Talebi sen ve yetkililer görür; aynı anda bir talep açabilirsin.';

/** Talep oluşturma paneli mesajı (banner görselli). */
async function panelPayload(guild, { title = 'Destek Talebi', description = DEFAULT_PANEL_TEXT } = {}) {
  const png = cards.banner({ category: 'Destek', title, subtitle: 'Yetkililerle özel görüşme', locale: 'tr-TR' });
  return {
    embeds: [
      png
        ? ui.panel({ description, image: 'attachment://destek.png' })
        : ui.panel({ category: 'Destek', title, description, thumbnail: guild.iconURL() ?? undefined }),
    ],
    files: png ? [new AttachmentBuilder(png, { name: 'destek.png', description: title })] : [],
    components: [new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId('t:open').setLabel('Talep Oluştur').setStyle(ButtonStyle.Primary))],
  };
}

async function onOpen(interaction) {
  const g = store.guild(interaction.guildId);
  const s = g.settings;
  if (!s.ticketRole) return say(interaction, fail('Ticket sistemi henüz yapılandırılmamış. Bir yetkili `/ayarlar ticket` komutunu kullanmalı.'));
  const existing = Object.entries(g.tickets).find(([id, t]) => t.ownerId === interaction.user.id && interaction.guild.channels.cache.has(id));
  if (existing) return say(interaction, fail(`Zaten açık bir talebiniz var: <#${existing[0]}>`));

  return interaction.showModal(
    new ModalBuilder()
      .setCustomId('t:form')
      .setTitle('Destek Talebi')
      .addComponents(
        new ActionRowBuilder().addComponents(
          new TextInputBuilder().setCustomId('subject').setLabel('Konu').setPlaceholder('Kısaca konuyu yazın').setStyle(TextInputStyle.Short).setRequired(true).setMaxLength(80),
        ),
        new ActionRowBuilder().addComponents(
          new TextInputBuilder().setCustomId('description').setLabel('Açıklama').setPlaceholder('Sorununuzu ayrıntılı anlatın').setStyle(TextInputStyle.Paragraph).setRequired(true).setMaxLength(1000),
        ),
      ),
  );
}

async function onForm(interaction) {
  const { guild, user } = interaction;
  const g = store.guild(guild.id);
  const s = g.settings;
  await interaction.deferReply({ flags: EPHEMERAL });

  const number = ++g.ticketCounter;
  const overwrites = [
    { id: guild.roles.everyone.id, deny: [P.ViewChannel] },
    { id: user.id, allow: MEMBER_PERMS },
    { id: guild.members.me.id, allow: [...MEMBER_PERMS, P.ManageChannels] },
  ];
  if (s.ticketRole) overwrites.push({ id: s.ticketRole, allow: [...MEMBER_PERMS, P.ManageMessages] });

  let channel;
  try {
    channel = await guild.channels.create({
      name: `ticket-${pad(number)}`,
      type: ChannelType.GuildText,
      parent: s.ticketCategory && guild.channels.cache.has(s.ticketCategory) ? s.ticketCategory : null,
      topic: `Destek talebi • ${user.tag} • ${user.id}`,
      permissionOverwrites: overwrites,
      reason: `Ticket #${pad(number)}`,
    });
  } catch (err) {
    console.error('[ticket] kanal açılamadı:', err.message);
    return interaction.editReply({ embeds: [fail('Talep kanalı oluşturulamadı. Botun **Kanalları Yönet** yetkisi olduğundan emin olun.')] });
  }

  const t = {
    ownerId: user.id,
    number,
    subject: interaction.fields.getTextInputValue('subject').trim(),
    description: interaction.fields.getTextInputValue('description').trim(),
    createdAt: Date.now(),
  };
  g.tickets[channel.id] = t;
  store.save();

  await channel.send({
    content: `${user}${s.ticketRole ? ` <@&${s.ticketRole}>` : ''}`,
    ...renderTicket(t),
    allowedMentions: { users: [user.id], roles: s.ticketRole ? [s.ticketRole] : [] },
  });
  return interaction.editReply({ embeds: [ui.ok(`Talebiniz oluşturuldu: ${channel}`)] });
}

async function onClaim(interaction) {
  const g = store.guild(interaction.guildId);
  const t = ticketOf(g, interaction.channelId);
  if (!t) return say(interaction, fail('Bu kanal bir ticket değil.'));
  if (!isStaff(interaction, g.settings)) return say(interaction, fail('Bu işlemi yalnızca ticket yetkilileri yapabilir.'));
  t.claimedBy = interaction.user.id;
  store.save();
  await interaction.update(renderTicket(t));
  return interaction.channel.send({ embeds: [ui.info(`${interaction.user} bu talebe bakacak.`)] }).catch(() => {});
}

async function onCloseRequest(interaction) {
  const g = store.guild(interaction.guildId);
  const t = ticketOf(g, interaction.channelId);
  if (!t) return say(interaction, fail('Bu kanal bir ticket değil.'));
  if (interaction.user.id !== t.ownerId && !isStaff(interaction, g.settings)) {
    return say(interaction, fail('Talebi yalnızca talep sahibi veya yetkililer kapatabilir.'));
  }
  return interaction.reply({
    embeds: [ui.warn('Talep kapatılacak ve konuşma kaydı alınarak kanal silinecek. Emin misiniz?')],
    components: [
      new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId('t:confirm').setLabel('Evet, kapat').setStyle(ButtonStyle.Danger)),
    ],
    flags: EPHEMERAL,
  });
}

async function transcript(channel, t, closedBy) {
  const all = [];
  let before;
  for (let page = 0; page < 20; page++) {
    const batch = await channel.messages.fetch({ limit: 100, before }).catch(() => null);
    if (!batch?.size) break;
    all.push(...batch.values());
    before = batch.last().id;
    if (batch.size < 100) break;
  }
  all.reverse();
  const stamp = (ms) => new Date(ms).toISOString().replace('T', ' ').slice(0, 19);
  const lines = [
    `Ticket #${pad(t.number)}  •  Konu: ${t.subject}`,
    `Talep sahibi: ${t.ownerId}`,
    `Kapatan: ${closedBy.tag} (${closedBy.id})`,
    `Açılış: ${stamp(t.createdAt)} UTC  •  Kapanış: ${stamp(Date.now())} UTC`,
    '-'.repeat(60),
  ];
  for (const m of all) {
    const text = m.content || (m.embeds.length ? `[embed: ${m.embeds[0].title ?? m.embeds[0].author?.name ?? '—'}]` : '');
    lines.push(`[${stamp(m.createdTimestamp)}] ${m.author.tag}: ${text}`);
    for (const a of m.attachments.values()) lines.push(`    [ek] ${a.url}`);
  }
  return { file: new AttachmentBuilder(Buffer.from(lines.join('\n'), 'utf8'), { name: `ticket-${pad(t.number)}.txt` }), count: all.length };
}

async function onConfirm(interaction) {
  const { guild, channel, user } = interaction;
  const g = store.guild(guild.id);
  const t = ticketOf(g, channel.id);
  if (!t) return interaction.update({ content: 'Bu kanal bir ticket değil.', embeds: [], components: [] });
  if (user.id !== t.ownerId && !isStaff(interaction, g.settings)) {
    return interaction.update({ content: 'Yetkiniz yok.', embeds: [], components: [] });
  }

  delete g.tickets[channel.id];
  store.save();
  await interaction.update({ embeds: [ui.info('Talep kapatılıyor, kanal birkaç saniye içinde silinecek.')], components: [] });

  const { file, count } = await transcript(channel, t, user);
  const summary = ui.panel({
    category: 'Destek talebi',
    title: `#${pad(t.number)} kapatıldı`,
    color: colors.accent,
    fields: [
      { name: 'Konu', value: t.subject },
      { name: 'Talep sahibi', value: `<@${t.ownerId}>`, inline: true },
      { name: 'Kapatan', value: `${user}`, inline: true },
      { name: 'İlgilenen', value: t.claimedBy ? `<@${t.claimedBy}>` : '—', inline: true },
      { name: 'Süre', value: formatDuration(Date.now() - t.createdAt), inline: true },
      { name: 'Mesaj', value: String(count), inline: true },
    ],
    timestamp: true,
  });
  await sendLog(guild, { embeds: [summary], files: [file] }, g.settings.ticketLog ?? g.settings.logChannel);
  const owner = await guild.members.fetch(t.ownerId).catch(() => null);
  await owner?.send({ embeds: [summary], files: [new AttachmentBuilder(file.attachment, { name: file.name })] }).catch(() => {});

  await sleep(4000);
  await channel.delete(`Ticket #${pad(t.number)} kapatıldı`).catch(() => {});
}

module.exports = {
  prefix: 't',
  pad,
  isStaff,
  renderTicket,
  panelPayload,
  async button(interaction, [action]) {
    if (action === 'open') return onOpen(interaction);
    if (action === 'claim') return onClaim(interaction);
    if (action === 'close') return onCloseRequest(interaction);
    if (action === 'confirm') return onConfirm(interaction);
  },
  async modal(interaction, [action]) {
    if (action === 'form') return onForm(interaction);
  },
};
