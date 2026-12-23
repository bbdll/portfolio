const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { fail, ok, say } = require('../utils/helpers');

const TEXT = [ChannelType.GuildText, ChannelType.GuildAnnouncement];
const DEFAULT_WELCOME = '{user} katıldı. {server} artık **{count}** kişi.';
const DEFAULT_LEAVE = '**{username}** sunucudan ayrıldı.';

const ch = (id) => (id ? `<#${id}>` : '—');
const role = (id) => (id ? `<@&${id}>` : '—');
const off = (interaction) => interaction.options.getBoolean('kapat') === true;
const channelOpt = (o, desc = 'Kanal') => o.setName('kanal').setDescription(desc).addChannelTypes(...TEXT);
const closeOpt = (o) => o.setName('kapat').setDescription('Bu özelliği kapat');

const handlers = {
  async goster(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const lines = (...rows) => rows.map(([label, value]) => `${label}: ${value}`).join('\n');
    return say(
      interaction,
      ui.panel({
        title: interaction.guild.name,
        thumbnail: interaction.guild.iconURL() ?? undefined,
        fields: [
          { name: 'Günlükler', value: lines(['Sunucu', ch(s.logChannel)], ['Ses', ch(s.voiceLogChannel)]), inline: true },
          { name: 'Karşılama', value: lines(['Hoş geldin', ch(s.welcomeChannel)], ['Ayrılma', ch(s.leaveChannel)], ['Otorol', role(s.autoRole)]), inline: true },
          {
            name: 'Destek ve kayıt',
            value: lines(['Ticket', ch(s.ticketCategory)], ['Yetkili', role(s.ticketRole)], ['Kayıtlı', role(s.registeredRole)], ['Kayıtsız', role(s.unregisteredRole)]),
            inline: true,
          },
          { name: 'Topluluk', value: lines(['Seviye', s.levelDisabled ? 'kapalı' : 'açık'], ['Bildirim', ch(s.levelChannel)], ['Öneri', ch(s.suggestionChannel)]), inline: true },
          { name: '5v5', value: lines(['Kategori', ch(s.matchCategory)], ['Lobi sesi', ch(s.matchLobbyVoice)], ['Yetkili', role(s.matchRole)], ['Ping', role(s.matchPingRole)]), inline: true },
        ],
      }),
    );
  },

  async log(interaction) {
    const s = store.guild(interaction.guildId).settings;
    if (off(interaction)) {
      delete s.logChannel;
      delete s.voiceLogChannel;
      store.save();
      return say(interaction, ok('Günlük kanalları kaldırıldı.'));
    }
    const channel = interaction.options.getChannel('kanal');
    const voice = interaction.options.getChannel('ses_kanali');
    if (!channel && !voice) return say(interaction, fail('En az bir kanal seçin.'));
    if (channel) s.logChannel = channel.id;
    if (voice) s.voiceLogChannel = voice.id;
    store.save();
    return say(interaction, ok(`Günlükler güncellendi.\nSunucu günlüğü: ${ch(s.logChannel)}\nSes günlüğü: ${ch(s.voiceLogChannel)}`));
  },

  async hosgeldin(interaction) {
    const s = store.guild(interaction.guildId).settings;
    if (off(interaction)) {
      delete s.welcomeChannel;
      store.save();
      return say(interaction, ok('Hoş geldin mesajı kapatıldı.'));
    }
    const channel = interaction.options.getChannel('kanal');
    const message = interaction.options.getString('mesaj');
    if (!channel && !message) return say(interaction, fail('Kanal ya da mesaj belirtin.'));
    if (channel) s.welcomeChannel = channel.id;
    if (message) s.welcomeMessage = message;
    store.save();
    return say(
      interaction,
      ok(`Hoş geldin mesajı ${ch(s.welcomeChannel)} kanalında gönderilecek.\n${ui.subtext('Değişkenler: {user} {username} {server} {count}')}\n> ${s.welcomeMessage ?? DEFAULT_WELCOME}`),
    );
  },

  async cikis(interaction) {
    const s = store.guild(interaction.guildId).settings;
    if (off(interaction)) {
      delete s.leaveChannel;
      store.save();
      return say(interaction, ok('Ayrılma mesajı kapatıldı.'));
    }
    const channel = interaction.options.getChannel('kanal');
    const message = interaction.options.getString('mesaj');
    if (!channel && !message) return say(interaction, fail('Kanal ya da mesaj belirtin.'));
    if (channel) s.leaveChannel = channel.id;
    if (message) s.leaveMessage = message;
    store.save();
    return say(interaction, ok(`Ayrılma mesajı ${ch(s.leaveChannel)} kanalında gönderilecek.\n> ${s.leaveMessage ?? DEFAULT_LEAVE}`));
  },

  async otorol(interaction) {
    const s = store.guild(interaction.guildId).settings;
    if (off(interaction)) {
      delete s.autoRole;
      store.save();
      return say(interaction, ok('Otomatik rol kapatıldı.'));
    }
    const r = interaction.options.getRole('rol');
    if (!r) return say(interaction, fail('Bir rol seçin.'));
    const problem = roleProblem(interaction, r);
    if (problem) return say(interaction, fail(problem));
    s.autoRole = r.id;
    store.save();
    return say(interaction, ok(`Yeni üyelere otomatik olarak ${r} rolü verilecek.`));
  },

  async seviye(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const channel = interaction.options.getChannel('kanal');
    const state = interaction.options.getString('durum');
    if (!channel && !state) return say(interaction, fail('Kanal ya da durum belirtin.'));
    if (channel) s.levelChannel = channel.id;
    if (state) s.levelDisabled = state === 'off';
    store.save();
    return say(interaction, ok(`Seviye sistemi **${s.levelDisabled ? 'kapalı' : 'açık'}**. Bildirim kanalı: ${s.levelChannel ? ch(s.levelChannel) : 'mesajın yazıldığı kanal'}`));
  },

  async 'seviye-rol'(interaction) {
    const g = store.guild(interaction.guildId);
    const level = interaction.options.getInteger('seviye', true);
    const r = interaction.options.getRole('rol');
    if (!r) {
      if (!g.levelRoles[level]) return say(interaction, fail(`${level}. seviye için ayarlı rol yok.`));
      delete g.levelRoles[level];
      store.save();
      return say(interaction, ok(`${level}. seviye rol ödülü kaldırıldı.`));
    }
    const problem = roleProblem(interaction, r);
    if (problem) return say(interaction, fail(problem));
    g.levelRoles[level] = r.id;
    store.save();
    return say(interaction, ok(`${level}. seviyeye ulaşanlara ${r} rolü verilecek.`));
  },

  async ticket(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const category = interaction.options.getChannel('kategori');
    const staff = interaction.options.getRole('yetkili_rol');
    const log = interaction.options.getChannel('kayit_kanali');
    if (!category && !staff && !log) return say(interaction, fail('En az bir ayar belirtin.'));
    if (category) s.ticketCategory = category.id;
    if (staff) s.ticketRole = staff.id;
    if (log) s.ticketLog = log.id;
    store.save();
    return say(interaction, ok(`Ticket ayarları güncellendi.\nKategori: ${ch(s.ticketCategory)}\nYetkili: ${role(s.ticketRole)}\nKayıtlar: ${ch(s.ticketLog)}`));
  },

  async kayit(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const registered = interaction.options.getRole('kayitli_rol');
    const unregistered = interaction.options.getRole('kayitsiz_rol');
    if (!registered && !unregistered) return say(interaction, fail('En az bir rol belirtin.'));
    for (const r of [registered, unregistered]) {
      const problem = r && roleProblem(interaction, r);
      if (problem) return say(interaction, fail(problem));
    }
    if (registered) s.registeredRole = registered.id;
    if (unregistered) s.unregisteredRole = unregistered.id;
    store.save();
    return say(interaction, ok(`Kayıt rolleri güncellendi.\nKayıtlı: ${role(s.registeredRole)}\nKayıtsız: ${role(s.unregisteredRole)}\n${ui.subtext('Kayıtsız rol, yeni gelen herkese otomatik verilir.')}`));
  },

  async oneri(interaction) {
    const s = store.guild(interaction.guildId).settings;
    if (off(interaction)) {
      delete s.suggestionChannel;
      store.save();
      return say(interaction, ok('Öneri sistemi kapatıldı.'));
    }
    const channel = interaction.options.getChannel('kanal');
    if (!channel) return say(interaction, fail('Bir kanal seçin.'));
    s.suggestionChannel = channel.id;
    store.save();
    return say(interaction, ok(`Öneriler ${channel} kanalına gönderilecek.`));
  },
};

/** Botun yönetemeyeceği ya da elle verilemeyecek rolleri ayıklar. */
function roleProblem(interaction, r) {
  if (r.managed || r.id === interaction.guild.id) return 'Bu rol bir bot/entegrasyon rolü ya da @everyone, seçilemez.';
  if (interaction.guild.members.me.roles.highest.position <= r.position) return `${r} rolü botun rolünden yüksek ya da eşit. Bot rolünü yukarı taşıyın.`;
  return null;
}

module.exports = {
  category: 'Ayarlar',
  data: new SlashCommandBuilder()
    .setName('ayarlar')
    .setDescription('Sunucu ayarlarını yönet')
    .setDefaultMemberPermissions(P.ManageGuild)
    .addSubcommand((s) => s.setName('goster').setDescription('Tüm ayarları göster'))
    .addSubcommand((s) =>
      s
        .setName('log')
        .setDescription('Günlük (log) kanallarını ayarla')
        .addChannelOption((o) => channelOpt(o, 'Moderasyon ve sunucu günlüğü kanalı'))
        .addChannelOption((o) => o.setName('ses_kanali').setDescription('Ses giriş/çıkış günlüğü kanalı').addChannelTypes(...TEXT))
        .addBooleanOption(closeOpt),
    )
    .addSubcommand((s) =>
      s
        .setName('hosgeldin')
        .setDescription('Hoş geldin mesajını ayarla')
        .addChannelOption((o) => channelOpt(o, 'Mesajın gönderileceği kanal'))
        .addStringOption((o) => o.setName('mesaj').setDescription('Özel mesaj. Değişkenler: {user} {username} {server} {count}').setMaxLength(500))
        .addBooleanOption(closeOpt),
    )
    .addSubcommand((s) =>
      s
        .setName('cikis')
        .setDescription('Ayrılma mesajını ayarla')
        .addChannelOption((o) => channelOpt(o, 'Mesajın gönderileceği kanal'))
        .addStringOption((o) => o.setName('mesaj').setDescription('Özel mesaj. Değişkenler: {user} {username} {server} {count}').setMaxLength(500))
        .addBooleanOption(closeOpt),
    )
    .addSubcommand((s) =>
      s
        .setName('otorol')
        .setDescription('Yeni üyelere otomatik verilecek rol')
        .addRoleOption((o) => o.setName('rol').setDescription('Rol'))
        .addBooleanOption(closeOpt),
    )
    .addSubcommand((s) =>
      s
        .setName('seviye')
        .setDescription('Seviye sistemi ayarları')
        .addChannelOption((o) => channelOpt(o, 'Seviye atlama bildirimlerinin kanalı'))
        .addStringOption((o) => o.setName('durum').setDescription('Sistemi aç/kapat').addChoices({ name: 'Açık', value: 'on' }, { name: 'Kapalı', value: 'off' })),
    )
    .addSubcommand((s) =>
      s
        .setName('seviye-rol')
        .setDescription('Bir seviyeye ulaşınca verilecek rol ödülü')
        .addIntegerOption((o) => o.setName('seviye').setDescription('Seviye').setRequired(true).setMinValue(1).setMaxValue(500))
        .addRoleOption((o) => o.setName('rol').setDescription('Rol (boş bırakırsan ödül kaldırılır)')),
    )
    .addSubcommand((s) =>
      s
        .setName('ticket')
        .setDescription('Ticket sistemi ayarları')
        .addChannelOption((o) => o.setName('kategori').setDescription('Ticket kanallarının açılacağı kategori').addChannelTypes(ChannelType.GuildCategory))
        .addRoleOption((o) => o.setName('yetkili_rol').setDescription('Ticketlara bakacak yetkili rolü'))
        .addChannelOption((o) => o.setName('kayit_kanali').setDescription('Kapanan ticket kayıtlarının gönderileceği kanal').addChannelTypes(...TEXT)),
    )
    .addSubcommand((s) =>
      s
        .setName('kayit')
        .setDescription('Üye kayıt rolleri')
        .addRoleOption((o) => o.setName('kayitli_rol').setDescription('Kayıt olunca verilecek rol'))
        .addRoleOption((o) => o.setName('kayitsiz_rol').setDescription('Yeni gelenlere verilen, kayıtta alınan rol')),
    )
    .addSubcommand((s) =>
      s
        .setName('oneri')
        .setDescription('Öneri kanalını ayarla')
        .addChannelOption((o) => channelOpt(o, 'Önerilerin gönderileceği kanal'))
        .addBooleanOption(closeOpt),
    ),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
  DEFAULT_WELCOME,
  DEFAULT_LEAVE,
};
