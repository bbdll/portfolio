const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { fail, ok, say, unix } = require('../utils/helpers');
const guard = require('../features/guard');

const on = (v) => (v ? 'açık' : 'kapalı');
const choices = (obj) => Object.entries(obj).map(([value, name]) => ({ name, value }));
const stateOption = (o) => o.setName('durum').setDescription('Açık mı, kapalı mı?').setRequired(true).addChoices({ name: 'Açık', value: 'on' }, { name: 'Kapalı', value: 'off' });

const ownerOnly = (interaction) => {
  if (interaction.user.id === interaction.guild.ownerId) return true;
  say(interaction, fail('Guard ayarlarını yalnızca **sunucu sahibi** değiştirebilir.'));
  return false;
};

/** Bot rolü yeterince yukarıda mı: üstündeki roller güvenli listedeyse sorun yok. */
function rankNote(guild) {
  if (guild.roles.highest.id === guild.members.me.roles.highest.id) return 'en üstte';
  const above = guard.untrustedRolesAbove(guild);
  return above.length
    ? `bot rolünün üstünde güvenli listede olmayan roller var (${above.map((r) => `<@&${r.id}>`).join(', ')}), bot rolünü bunların üstüne taşıyın`
    : 'uygun (üstteki roller güvenli listede)';
}

function readiness(guild) {
  const me = guild.members.me;
  return [
    `Yönetici yetkisi: ${me.permissions.has(P.Administrator) ? 'var' : 'yok (gerekli)'}`,
    `Rol sıralaması: ${rankNote(guild)}`,
  ];
}

const handlers = {
  async durum(interaction) {
    const guild = interaction.guild;
    const cfg = guard.config(guild.id);
    const trusted = [...cfg.whitelistUsers.map((id) => `<@${id}>`), ...cfg.whitelistRoles.map((id) => `<@&${id}>`)];
    return say(
      interaction,
      ui.panel({
        title: 'Guard',
        thumbnail: guild.iconURL() ?? undefined,
        description: `Sistem **${on(cfg.enabled)}** · ceza: ${guard.PUNISHMENTS[cfg.punishment].toLowerCase()} · limit: ${cfg.limit.count} işlem / ${cfg.limit.seconds} sn`,
        fields: [
          { name: 'Modüller', value: Object.entries(guard.MODULES).map(([key, name]) => `${name}: ${on(cfg.modules[key])}`).join('\n'), inline: true },
          {
            name: 'Raid',
            value: [
              `Raid modu: ${cfg.raid.active ? `aktif (<t:${unix(cfg.raid.until)}:R> biter)` : 'pasif'}`,
              `Otomatik tetikleme: ${cfg.raid.threshold ? `${cfg.raid.threshold} katılım / ${cfg.raid.seconds} sn` : 'kapalı'}`,
              `Asgari hesap yaşı: ${cfg.raid.minAgeDays ? `${cfg.raid.minAgeDays} gün` : 'kapalı'}`,
            ].join('\n'),
            inline: true,
          },
          { name: 'Güvenli liste', value: trusted.length ? trusted.join(', ') : 'Boş. Sunucu sahibi ve bot her zaman muaftır.' },
          { name: 'Hazırlık', value: readiness(guild).join('\n') },
        ],
      }),
    );
  },

  async sistem(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    cfg.enabled = interaction.options.getString('durum', true) === 'on';
    store.save();
    const notes = cfg.enabled ? `\n\n${readiness(interaction.guild).join('\n')}\n${ui.subtext('Başka botlar kanal/rol/webhook işlemi yapıyorsa onları /guard guvenli-ekle ile güvenli listeye ekleyin.')}` : '';
    return say(interaction, ok(`Guard sistemi **${cfg.enabled ? 'açıldı' : 'kapatıldı'}**.${notes}`));
  },

  async modul(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    const key = interaction.options.getString('modul', true);
    cfg.modules[key] = interaction.options.getString('durum', true) === 'on';
    store.save();
    return say(interaction, ok(`**${guard.MODULES[key]}** ${cfg.modules[key] ? 'açıldı' : 'kapatıldı'}.`));
  },

  async ceza(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    cfg.punishment = interaction.options.getString('tur', true);
    store.save();
    return say(interaction, ok(`İhlal durumunda uygulanacak ceza: **${guard.PUNISHMENTS[cfg.punishment]}**.`));
  },

  async limit(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    cfg.limit = { count: interaction.options.getInteger('sayi', true), seconds: interaction.options.getInteger('sure', true) };
    store.save();
    return say(interaction, ok(`Bir yetkili ${cfg.limit.seconds} saniyede **${cfg.limit.count}** kişiyi yasaklar/atarsa cezalandırılır.`));
  },

  async 'guvenli-ekle'(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    const user = interaction.options.getUser('kullanici');
    const role = interaction.options.getRole('rol');
    if (!user && !role) return say(interaction, fail('Bir kullanıcı (bot dahil) ya da rol seçin.'));
    if (user && !cfg.whitelistUsers.includes(user.id)) cfg.whitelistUsers.push(user.id);
    if (role && !cfg.whitelistRoles.includes(role.id)) cfg.whitelistRoles.push(role.id);
    store.save();
    return say(interaction, ok(`Güvenli listeye eklendi: ${[user, role].filter(Boolean).join(', ')}`));
  },

  async 'guvenli-cikar'(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    const user = interaction.options.getUser('kullanici');
    const role = interaction.options.getRole('rol');
    if (!user && !role) return say(interaction, fail('Bir kullanıcı ya da rol seçin.'));
    if (user) cfg.whitelistUsers = cfg.whitelistUsers.filter((id) => id !== user.id);
    if (role) cfg.whitelistRoles = cfg.whitelistRoles.filter((id) => id !== role.id);
    store.save();
    return say(interaction, ok(`Güvenli listeden çıkarıldı: ${[user, role].filter(Boolean).join(', ')}`));
  },

  async 'guvenli-liste'(interaction) {
    const cfg = guard.config(interaction.guildId);
    const users = cfg.whitelistUsers.map((id) => `<@${id}>`).join('\n') || 'Yok';
    const roles = cfg.whitelistRoles.map((id) => `<@&${id}>`).join('\n') || 'Yok';
    return say(
      interaction,
      ui.panel({
        category: 'Guard',
        title: 'Güvenli liste',
        description: 'Bu kullanıcı ve roller guard kısıtlamalarından muaftır. Sunucu sahibi ve bot listede olmasa da muaftır.',
        fields: [
          { name: 'Kullanıcılar', value: users, inline: true },
          { name: 'Roller', value: roles, inline: true },
        ],
      }),
    );
  },

  async tara(interaction) {
    const { guild } = interaction;
    await interaction.deferReply({ flags: 64 });
    await guild.members.fetch().catch(() => {});

    const risky = guild.roles.cache
      .filter((r) => r.id !== guild.id && r.permissions.any(guard.DANGEROUS))
      .sort((a, b) => b.position - a.position);
    const roleLines = risky.map((r) => `${r}  ${ui.subtext(`${r.permissions.has('Administrator') ? 'Yönetici' : 'Yönetim yetkisi'} • ${r.members.size} üye${r.managed ? ' • bot rolü' : ''}`)}`);

    const admins = guild.members.cache.filter((m) => m.id !== guild.ownerId && m.permissions.has('Administrator'));
    const adminBots = admins.filter((m) => m.user.bot);
    const adminHumans = admins.filter((m) => !m.user.bot);

    const warnings = [];
    if (guild.roles.everyone.permissions.any(guard.DANGEROUS)) warnings.push('**@everyone rolünde yönetim yetkisi var.** Hemen kaldırın.');
    const above = guard.untrustedRolesAbove(guild);
    if (above.length) warnings.push(`Bot rolünün üstünde güvenli listede olmayan roller var: ${above.map((r) => `<@&${r.id}>`).join(', ')}.`);
    if (!guild.members.me.permissions.has('Administrator')) warnings.push('Botun Yönetici yetkisi yok.');
    if (adminHumans.size > 5) warnings.push(`${adminHumans.size} kişide Yönetici yetkisi var; gerekmeyenlerden alın.`);
    if (!guard.config(guild.id).enabled) warnings.push('Guard sistemi kapalı. `/guard sistem` ile açın.');

    const list = (items, max = 10) => (items.length ? items.slice(0, max).join('\n') + (items.length > max ? `\n${ui.subtext(`+${items.length - max} daha`)}` : '') : 'Yok');
    return interaction.editReply({
      embeds: [
        ui.panel({
          category: 'Guard',
          title: 'Güvenlik taraması',
          color: warnings.length ? colors.warn : colors.success,
          description: warnings.length ? warnings.map((w) => `• ${w}`).join('\n') : 'Önemli bir risk bulunmadı.',
          fields: [
            { name: `Yönetim yetkili roller (${risky.size})`, value: list([...roleLines]) },
            { name: `Yönetici yetkili bot hesapları (${adminBots.size})`, value: list(adminBots.map((m) => `${m}`)) },
            { name: `Yönetici yetkili kişiler (${adminHumans.size})`, value: list(adminHumans.map((m) => `${m}`)) },
          ],
          footerText: 'Sunucu sahibi listelerde gösterilmez',
        }),
      ],
    });
  },

  async 'raid-modu'(interaction) {
    if (!ownerOnly(interaction)) return;
    const enable = interaction.options.getString('durum', true) === 'on';
    if (enable) await guard.activateRaidMode(interaction.guild, `${interaction.user} tarafından elle açıldı.`);
    else await guard.deactivateRaidMode(interaction.guild, `${interaction.user} tarafından kapatıldı.`);
    return say(interaction, ok(enable ? `Raid modu **10 dakika** boyunca açık. Bu sürede yeni üyeler kabul edilmez.` : 'Raid modu kapatıldı.'));
  },

  async 'raid-esik'(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    cfg.raid.threshold = interaction.options.getInteger('sayi', true);
    cfg.raid.seconds = interaction.options.getInteger('sure') ?? cfg.raid.seconds;
    store.save();
    return say(
      interaction,
      ok(cfg.raid.threshold ? `${cfg.raid.seconds} saniyede **${cfg.raid.threshold}** katılım olursa raid modu otomatik açılır.` : 'Otomatik raid tespiti kapatıldı.'),
    );
  },

  async 'hesap-yasi'(interaction) {
    if (!ownerOnly(interaction)) return;
    const cfg = guard.config(interaction.guildId);
    cfg.raid.minAgeDays = interaction.options.getInteger('gun', true);
    store.save();
    return say(interaction, ok(cfg.raid.minAgeDays ? `**${cfg.raid.minAgeDays}** günden yeni hesaplar sunucudan atılacak.` : 'Hesap yaşı filtresi kapatıldı.'));
  },

  async log(interaction) {
    if (!ownerOnly(interaction)) return;
    const channel = interaction.options.getChannel('kanal', true);
    store.guild(interaction.guildId).settings.guardLogChannel = channel.id;
    store.save();
    return say(interaction, ok(`Guard bildirimleri ${channel} kanalına gönderilecek.`));
  },
};

module.exports = {
  category: 'Guard',
  data: new SlashCommandBuilder()
    .setName('guard')
    .setDescription('Sunucu koruma sistemi')
    .setDefaultMemberPermissions(P.Administrator)
    .addSubcommand((s) => s.setName('durum').setDescription('Koruma durumunu ve hazırlık kontrolünü göster'))
    .addSubcommand((s) => s.setName('sistem').setDescription('Guard sistemini aç/kapat').addStringOption(stateOption))
    .addSubcommand((s) =>
      s
        .setName('modul')
        .setDescription('Tek bir koruma modülünü aç/kapat')
        .addStringOption((o) => o.setName('modul').setDescription('Modül').setRequired(true).addChoices(...choices(guard.MODULES)))
        .addStringOption(stateOption),
    )
    .addSubcommand((s) =>
      s
        .setName('ceza')
        .setDescription('İhlal yapana uygulanacak ceza')
        .addStringOption((o) => o.setName('tur').setDescription('Ceza').setRequired(true).addChoices(...choices(guard.PUNISHMENTS))),
    )
    .addSubcommand((s) =>
      s
        .setName('limit')
        .setDescription('Toplu ban/kick limitini ayarla')
        .addIntegerOption((o) => o.setName('sayi').setDescription('İzin verilen işlem sayısı').setRequired(true).setMinValue(2).setMaxValue(20))
        .addIntegerOption((o) => o.setName('sure').setDescription('Kaç saniye içinde').setRequired(true).setMinValue(10).setMaxValue(600)),
    )
    .addSubcommand((s) =>
      s
        .setName('guvenli-ekle')
        .setDescription('Güvenli listeye kullanıcı/bot veya rol ekle')
        .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı ya da bot'))
        .addRoleOption((o) => o.setName('rol').setDescription('Rol')),
    )
    .addSubcommand((s) =>
      s
        .setName('guvenli-cikar')
        .setDescription('Güvenli listeden çıkar')
        .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı ya da bot'))
        .addRoleOption((o) => o.setName('rol').setDescription('Rol')),
    )
    .addSubcommand((s) => s.setName('guvenli-liste').setDescription('Güvenli listeyi göster'))
    .addSubcommand((s) => s.setName('tara').setDescription('Riskli rol, bot ve yönetici yetkilerini tarar'))
    .addSubcommand((s) => s.setName('raid-modu').setDescription('Raid modunu elle aç/kapat (açıkken yeni üyeler atılır)').addStringOption(stateOption))
    .addSubcommand((s) =>
      s
        .setName('raid-esik')
        .setDescription('Raid modunun otomatik tetikleneceği katılım hızı')
        .addIntegerOption((o) => o.setName('sayi').setDescription('Katılım sayısı (0 = kapat)').setRequired(true).setMinValue(0).setMaxValue(50))
        .addIntegerOption((o) => o.setName('sure').setDescription('Kaç saniye içinde').setMinValue(5).setMaxValue(120)),
    )
    .addSubcommand((s) =>
      s
        .setName('hesap-yasi')
        .setDescription('Asgari hesap yaşı (daha yeni hesaplar atılır)')
        .addIntegerOption((o) => o.setName('gun').setDescription('Gün (0 = kapat)').setRequired(true).setMinValue(0).setMaxValue(365)),
    )
    .addSubcommand((s) =>
      s
        .setName('log')
        .setDescription('Guard bildirim kanalı')
        .addChannelOption((o) => o.setName('kanal').setDescription('Kanal').setRequired(true).addChannelTypes(ChannelType.GuildText, ChannelType.GuildAnnouncement)),
    ),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
