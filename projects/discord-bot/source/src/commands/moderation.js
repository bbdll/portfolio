const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const cases = require('../features/cases');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { canActOn, fail, formatDuration, ok, parseDuration, say, sendLog, unix } = require('../utils/helpers');

const MAX_TIMEOUT_MS = 28 * 86_400_000;
const NO_REASON = 'Belirtilmedi';

const reasonOf = (interaction) => (interaction.options.getString('sebep') ?? NO_REASON).slice(0, 400);
const auditReason = (interaction, reason) => `${interaction.user.tag}: ${reason}`.slice(0, 500);

/** Kompakt kayıt: kullanıcı, yetkili, varsa ayrıntılar ve alıntı olarak sebep. */
function caseEmbed({ title, color, target, mod, reason, details = [], caseId }) {
  return ui.panel({
    title,
    color,
    description: [`${target} (\`${target.id}\`) · yetkili ${mod}`, ...details, `> ${reason}`].join('\n'),
    footerText: caseId ? `Case #${caseId}` : undefined,
    timestamp: true,
  });
}

/** Kullanıcıya özel mesaj atmayı dener; kapalıysa sessizce geçer. */
async function notify(user, guild, title, reason, extra) {
  await user
    .send({
      embeds: [
        ui.panel({
          category: guild.name,
          title,
          description: `${reason}${extra ? `\n${extra}` : ''}`,
          color: colors.warn,
          thumbnail: guild.iconURL() ?? undefined,
        }),
      ],
    })
    .catch(() => {});
}

async function finish(interaction, embed) {
  await interaction.editReply({ embeds: [embed] });
  await sendLog(interaction.guild, embed);
}

const reasonOption = (o) => o.setName('sebep').setDescription('Sebep').setMaxLength(400);

const commands = [];
const add = (cmd) => commands.push({ category: 'Moderasyon', ...cmd });

add({
  data: new SlashCommandBuilder()
    .setName('ban')
    .setDescription('Bir kullanıcıyı sunucudan yasaklar')
    .setDefaultMemberPermissions(P.BanMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Yasaklanacak kullanıcı').setRequired(true))
    .addStringOption((o) => o.setName('sure').setDescription('Süreli ban (örn. 1d, 7d). Boşsa kalıcı'))
    .addIntegerOption((o) => o.setName('mesaj_sil').setDescription('Son kaç günün mesajları silinsin (0-7)').setMinValue(0).setMaxValue(7))
    .addStringOption(reasonOption),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const reason = reasonOf(interaction);
    const durationText = interaction.options.getString('sure');
    const duration = durationText ? parseDuration(durationText) : null;
    if (durationText && !duration) return say(interaction, fail('Süre biçimi geçersiz. Örnek: `30m`, `12h`, `7d`.'));

    const member = interaction.guild.members.cache.get(user.id) ?? (await interaction.guild.members.fetch(user.id).catch(() => null));
    if (member) {
      const problem = canActOn(interaction, member);
      if (problem) return say(interaction, fail(problem));
      if (!member.bannable) return say(interaction, fail('Bu kullanıcıyı yasaklayamıyorum.'));
    } else if (user.id === interaction.user.id) {
      return say(interaction, fail('Kendinizi yasaklayamazsınız.'));
    }

    await interaction.deferReply({ flags: 64 });
    await notify(user, interaction.guild, 'Sunucudan yasaklandınız', reason, duration ? `Süre: ${formatDuration(duration)}` : null);
    await interaction.guild.members.ban(user, {
      reason: auditReason(interaction, reason),
      deleteMessageSeconds: (interaction.options.getInteger('mesaj_sil') ?? 0) * 86400,
    });
    const g = store.guild(interaction.guildId);
    if (duration) g.tempBans[user.id] = { until: Date.now() + duration };
    else delete g.tempBans[user.id];
    store.save();
    const caseId = cases.record(interaction.guildId, { type: duration ? 'tempban' : 'ban', userId: user.id, modId: interaction.user.id, reason, extra: duration ? formatDuration(duration) : undefined });

    return finish(
      interaction,
      caseEmbed({
        title: duration ? 'Süreli yasaklama' : 'Kullanıcı yasaklandı',
        color: colors.error,
        target: user,
        mod: interaction.user,
        caseId,
        reason,
        details: duration ? [`Bitiş <t:${unix(Date.now() + duration)}:R>`] : [],
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('unban')
    .setDescription('Bir kullanıcının yasağını kaldırır')
    .setDefaultMemberPermissions(P.BanMembers)
    .addStringOption((o) => o.setName('kullanici_id').setDescription('Yasaklı kullanıcının ID değeri').setRequired(true))
    .addStringOption(reasonOption),
  async execute(interaction) {
    const id = interaction.options.getString('kullanici_id', true).trim();
    const reason = reasonOf(interaction);
    const ban = await interaction.guild.bans.fetch(id).catch(() => null);
    if (!ban) return say(interaction, fail('Bu ID ile yasaklı bir kullanıcı bulunamadı.'));
    await interaction.deferReply({ flags: 64 });
    await interaction.guild.bans.remove(id, auditReason(interaction, reason));
    const g = store.guild(interaction.guildId);
    delete g.tempBans[id];
    store.save();
    const caseId = cases.record(interaction.guildId, { type: 'unban', userId: id, modId: interaction.user.id, reason });
    return finish(
      interaction,
      caseEmbed({ title: 'Yasak kaldırıldı', color: colors.success, target: ban.user, mod: interaction.user, reason, caseId }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('kick')
    .setDescription('Bir kullanıcıyı sunucudan atar')
    .setDefaultMemberPermissions(P.KickMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Atılacak kullanıcı').setRequired(true))
    .addStringOption(reasonOption),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
    const problem = canActOn(interaction, member);
    if (problem) return say(interaction, fail(problem));
    if (!member.kickable) return say(interaction, fail('Bu kullanıcıyı atamıyorum.'));
    const reason = reasonOf(interaction);
    await interaction.deferReply({ flags: 64 });
    await notify(member.user, interaction.guild, 'Sunucudan atıldınız', reason);
    await member.kick(auditReason(interaction, reason));
    const caseId = cases.record(interaction.guildId, { type: 'kick', userId: member.id, modId: interaction.user.id, reason });
    return finish(interaction, caseEmbed({ title: 'Kullanıcı atıldı', color: colors.warn, target: member.user, mod: interaction.user, reason, caseId }));
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('timeout')
    .setDescription('Bir kullanıcıyı geçici olarak susturur')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Susturulacak kullanıcı').setRequired(true))
    .addStringOption((o) => o.setName('sure').setDescription('Süre (örn. 10m, 2h, 1d). En fazla 28 gün').setRequired(true))
    .addStringOption(reasonOption),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
    const duration = parseDuration(interaction.options.getString('sure', true));
    if (!duration) return say(interaction, fail('Süre biçimi geçersiz. Örnek: `10m`, `2h`, `1d`.'));
    if (duration > MAX_TIMEOUT_MS) return say(interaction, fail('Susturma süresi en fazla 28 gün olabilir.'));
    const problem = canActOn(interaction, member);
    if (problem) return say(interaction, fail(problem));
    if (!member.moderatable) return say(interaction, fail('Bu kullanıcıyı susturamıyorum.'));
    const reason = reasonOf(interaction);
    await interaction.deferReply({ flags: 64 });
    await member.timeout(duration, auditReason(interaction, reason));
    await notify(member.user, interaction.guild, 'Susturuldunuz', reason, `Süre: ${formatDuration(duration)}`);
    const caseId = cases.record(interaction.guildId, { type: 'timeout', userId: member.id, modId: interaction.user.id, reason, extra: formatDuration(duration) });
    return finish(
      interaction,
      caseEmbed({
        title: 'Kullanıcı susturuldu',
        color: colors.warn,
        target: member.user,
        mod: interaction.user,
        caseId,
        reason,
        details: [`Süre ${formatDuration(duration)} · bitiş <t:${unix(Date.now() + duration)}:R>`],
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('untimeout')
    .setDescription('Bir kullanıcının susturmasını kaldırır')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true)),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    if (!member?.isCommunicationDisabled()) return say(interaction, fail('Bu kullanıcı şu an susturulmuş değil.'));
    await member.timeout(null, auditReason(interaction, 'Susturma kaldırıldı'));
    cases.record(interaction.guildId, { type: 'untimeout', userId: member.id, modId: interaction.user.id, reason: 'Susturma kaldırıldı' });
    return say(interaction, ok(`${member} kullanıcısının susturması kaldırıldı.`));
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('uyar')
    .setDescription('Bir kullanıcıya uyarı verir')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Uyarılacak kullanıcı').setRequired(true))
    .addStringOption((o) => o.setName('sebep').setDescription('Sebep').setRequired(true).setMaxLength(400)),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
    const problem = canActOn(interaction, member);
    if (problem) return say(interaction, fail(problem));
    const reason = reasonOf(interaction);
    const g = store.guild(interaction.guildId);
    const list = (g.warns[member.id] ??= []);
    const entry = { id: (list.at(-1)?.id ?? 0) + 1, modId: interaction.user.id, reason, at: Date.now() };
    list.push(entry);
    store.save();
    const caseId = cases.record(interaction.guildId, { type: 'warn', userId: member.id, modId: interaction.user.id, reason });

    await interaction.deferReply({ flags: 64 });
    await notify(member.user, interaction.guild, 'Uyarı aldınız', reason, `Toplam uyarı sayınız: ${list.length}`);
    return finish(
      interaction,
      caseEmbed({
        title: `Uyarı verildi  •  #${entry.id}`,
        color: colors.warn,
        target: member.user,
        mod: interaction.user,
        caseId,
        reason,
        details: [`Toplam uyarı: ${list.length}`],
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('uyarilar')
    .setDescription('Bir kullanıcının uyarı geçmişini gösterir')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true)),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const list = store.guild(interaction.guildId).warns[user.id] ?? [];
    const body = list.length
      ? list
          .slice(-10)
          .map((w) => `**#${w.id}**  <t:${unix(w.at)}:d>  <@${w.modId}>\n${w.reason}`)
          .join('\n\n')
      : 'Bu kullanıcının uyarısı bulunmuyor.';
    return say(
      interaction,
      ui.panel({
        category: 'Moderasyon',
        title: `${user.displayName} • Uyarılar`,
        description: body,
        thumbnail: user.displayAvatarURL(),
        footerText: `${list.length} uyarı${list.length > 10 ? ' (son 10 gösteriliyor)' : ''}`,
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('uyari-sil')
    .setDescription('Bir uyarıyı siler')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
    .addIntegerOption((o) => o.setName('numara').setDescription('Uyarı numarası (/uyarilar ile görülür)').setRequired(true).setMinValue(1)),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const id = interaction.options.getInteger('numara', true);
    const g = store.guild(interaction.guildId);
    const list = g.warns[user.id] ?? [];
    const index = list.findIndex((w) => w.id === id);
    if (index === -1) return say(interaction, fail('Bu numarada bir uyarı bulunamadı.'));
    list.splice(index, 1);
    store.save();
    return say(interaction, ok(`${user} kullanıcısının #${id} numaralı uyarısı silindi.`));
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('temizle')
    .setDescription('Kanaldaki mesajları toplu siler')
    .setDefaultMemberPermissions(P.ManageMessages)
    .addIntegerOption((o) => o.setName('miktar').setDescription('Silinecek mesaj sayısı (1-100)').setRequired(true).setMinValue(1).setMaxValue(100))
    .addUserOption((o) => o.setName('kullanici').setDescription('Sadece bu kullanıcının mesajları')),
  async execute(interaction) {
    if (!interaction.memberPermissions?.has(P.ManageMessages)) return say(interaction, fail('Mesajları Yönet yetkisi gerekiyor.'));
    if (typeof interaction.channel?.bulkDelete !== 'function') return say(interaction, fail('Bu kanalda toplu silme desteklenmiyor.'));
    if (!interaction.appPermissions?.has([P.ViewChannel, P.ReadMessageHistory, P.ManageMessages])) return say(interaction, fail('Bota Kanalı Görüntüle, Mesaj Geçmişini Oku ve Mesajları Yönet yetkileri gerekiyor.'));
    const amount = interaction.options.getInteger('miktar', true);
    const user = interaction.options.getUser('kullanici');
    await interaction.deferReply({ flags: 64 });
    let messages = await interaction.channel.messages.fetch({ limit: 100 });
    if (user) messages = messages.filter((m) => m.author.id === user.id);
    const deleted = await interaction.channel.bulkDelete([...messages.values()].slice(0, amount), true);
    await interaction.editReply({ embeds: [ok(`${deleted.size} mesaj silindi.${deleted.size < amount ? '\n' + ui.subtext('14 günden eski mesajlar silinemez.') : ''}`)] });
    return sendLog(
      interaction.guild,
      ui.panel({
        category: 'Moderasyon',
        title: 'Mesajlar temizlendi',
        fields: [
          { name: 'Kanal', value: `${interaction.channel}`, inline: true },
          { name: 'Adet', value: String(deleted.size), inline: true },
          { name: 'Yetkili', value: `${interaction.user}`, inline: true },
        ],
        timestamp: true,
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('yavasmod')
    .setDescription('Kanalın yavaş mod süresini ayarlar')
    .setDefaultMemberPermissions(P.ManageChannels)
    .addIntegerOption((o) => o.setName('saniye').setDescription('Saniye (0 = kapat, en fazla 21600)').setRequired(true).setMinValue(0).setMaxValue(21600)),
  async execute(interaction) {
    const seconds = interaction.options.getInteger('saniye', true);
    await interaction.channel.setRateLimitPerUser(seconds);
    return say(interaction, ok(seconds ? `Yavaş mod **${formatDuration(seconds * 1000)}** olarak ayarlandı.` : 'Yavaş mod kapatıldı.'));
  },
});

for (const [name, lock] of [['kilitle', true], ['kilidi-ac', false]]) {
  add({
    data: new SlashCommandBuilder()
      .setName(name)
      .setDescription(lock ? 'Kanalı herkese mesaj yazmaya kapatır' : 'Kanalın kilidini açar')
      .setDefaultMemberPermissions(P.ManageChannels)
      .addChannelOption((o) =>
        o.setName('kanal').setDescription('Kanal (varsayılan: bu kanal)').addChannelTypes(ChannelType.GuildText, ChannelType.GuildAnnouncement),
      ),
    async execute(interaction) {
      const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
      await channel.permissionOverwrites.edit(interaction.guild.id, { SendMessages: lock ? false : null });
      return say(interaction, ok(`${channel} ${lock ? 'kilitlendi' : 'kilidi açıldı'}.`));
    },
  });
}

add({
  data: new SlashCommandBuilder()
    .setName('sicil')
    .setDescription('Bir kullanıcının tüm moderasyon geçmişini gösterir')
    .setDefaultMemberPermissions(P.ModerateMembers)
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true)),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const list = cases.forUser(interaction.guildId, user.id);
    const count = (type) => list.filter((c) => c.type === type).length;
    const body = list.length
      ? list
          .slice(-10)
          .reverse()
          .map((c) => `**#${c.id}**  ${cases.TYPES[c.type]}${c.extra ? ` (${c.extra})` : ''}  ${ui.subtext(`<t:${unix(c.at)}:d> • <@${c.modId}>`)}\n${c.reason}`)
          .join('\n\n')
      : 'Bu kullanıcının moderasyon kaydı bulunmuyor.';
    return say(
      interaction,
      ui.panel({
        category: 'Moderasyon',
        title: `${user.displayName} • Sicil`,
        thumbnail: user.displayAvatarURL(),
        description: body,
        fields: list.length
          ? [
              { name: 'Uyarı', value: String(count('warn')), inline: true },
              { name: 'Susturma', value: String(count('timeout')), inline: true },
              { name: 'Atma', value: String(count('kick')), inline: true },
              { name: 'Yasaklama', value: String(count('ban') + count('tempban')), inline: true },
            ]
          : [],
        footerText: list.length > 10 ? `${list.length} kayıt (son 10 gösteriliyor)` : `${list.length} kayıt`,
      }),
    );
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('rol')
    .setDescription('Kullanıcıya rol verir ya da alır')
    .setDefaultMemberPermissions(P.ManageRoles)
    .addSubcommand((s) =>
      s
        .setName('ver')
        .setDescription('Kullanıcıya rol ver')
        .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
        .addRoleOption((o) => o.setName('rol').setDescription('Rol').setRequired(true)),
    )
    .addSubcommand((s) =>
      s
        .setName('al')
        .setDescription('Kullanıcıdan rol al')
        .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
        .addRoleOption((o) => o.setName('rol').setDescription('Rol').setRequired(true)),
    ),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    const role = interaction.options.getRole('rol', true);
    if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
    if (role.managed || role.id === interaction.guild.id) return say(interaction, fail('Bu rol elle verilip alınamaz.'));
    const isOwner = interaction.user.id === interaction.guild.ownerId;
    if (!isOwner && interaction.member.roles.highest.position <= role.position) return say(interaction, fail('Bu rol sizin en yüksek rolünüzle aynı ya da daha yüksek.'));
    if (interaction.guild.members.me.roles.highest.position <= role.position) return say(interaction, fail('Bu rol botun rolünden yüksek ya da eşit. Bot rolünü yukarı taşıyın.'));

    if (interaction.options.getSubcommand() === 'ver') {
      await member.roles.add(role, auditReason(interaction, 'rol verildi'));
      return say(interaction, ok(`${member} kullanıcısına ${role} rolü verildi.`));
    }
    await member.roles.remove(role, auditReason(interaction, 'rol alındı'));
    return say(interaction, ok(`${member} kullanıcısından ${role} rolü alındı.`));
  },
});

add({
  data: new SlashCommandBuilder()
    .setName('nick')
    .setDescription('Bir kullanıcının sunucu takma adını değiştirir')
    .setDefaultMemberPermissions(P.ManageNicknames)
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
    .addStringOption((o) => o.setName('isim').setDescription('Yeni takma ad (boşsa sıfırlanır)').setMaxLength(32)),
  async execute(interaction) {
    const member = interaction.options.getMember('kullanici');
    if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
    const problem = canActOn(interaction, member);
    if (problem) return say(interaction, fail(problem));
    if (!member.manageable) return say(interaction, fail('Bu kullanıcının takma adını değiştiremiyorum.'));
    const name = interaction.options.getString('isim');
    await member.setNickname(name, auditReason(interaction, 'takma ad değişikliği'));
    return say(interaction, ok(name ? `${member} kullanıcısının takma adı **${name}** yapıldı.` : `${member} kullanıcısının takma adı sıfırlandı.`));
  },
});

const clear = commands.find((command) => command.data.name === 'temizle');
add({ ...clear, data: new SlashCommandBuilder().setName('sil').setDescription('Kanaldaki mesajları toplu siler').setDefaultMemberPermissions(P.ManageMessages).addIntegerOption((o) => o.setName('miktar').setDescription('Silinecek mesaj sayısı (1-100)').setRequired(true).setMinValue(1).setMaxValue(100)).addUserOption((o) => o.setName('kullanici').setDescription('Sadece bu kullanıcının mesajları')) });

module.exports = commands;
