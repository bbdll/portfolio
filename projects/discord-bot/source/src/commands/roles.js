const { ActionRowBuilder, AttachmentBuilder, ButtonBuilder, ButtonStyle, ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { canActOn, fail, ok, say, sendLog } = require('../utils/helpers');
const roles = require('../features/roles');
const cards = require('../utils/cards');

const TEXT = [ChannelType.GuildText, ChannelType.GuildAnnouncement];

/** Kayıt adını "Ahmet Yılmaz" biçimine getirir (Türkçe büyük/küçük harf kurallarıyla). */
const titleCase = (text) =>
  text
    .trim()
    .split(/\s+/)
    .map((w) => w.charAt(0).toLocaleUpperCase('tr-TR') + w.slice(1).toLocaleLowerCase('tr-TR'))
    .join(' ');

const commands = [
  {
    category: 'Kayıt',
    data: new SlashCommandBuilder()
      .setName('rolpanel')
      .setDescription('Butonlarla rol alınabilen bir panel gönderir')
      .setDefaultMemberPermissions(P.ManageRoles)
      .addStringOption((o) => o.setName('baslik').setDescription('Panel başlığı').setRequired(true).setMaxLength(100))
      .addRoleOption((o) => o.setName('rol1').setDescription('1. rol').setRequired(true))
      .addRoleOption((o) => o.setName('rol2').setDescription('2. rol'))
      .addRoleOption((o) => o.setName('rol3').setDescription('3. rol'))
      .addRoleOption((o) => o.setName('rol4').setDescription('4. rol'))
      .addRoleOption((o) => o.setName('rol5').setDescription('5. rol'))
      .addStringOption((o) => o.setName('aciklama').setDescription('Panel açıklaması').setMaxLength(1000))
      .addChannelOption((o) => o.setName('kanal').setDescription('Panelin gönderileceği kanal').addChannelTypes(...TEXT)),
    async execute(interaction) {
      const selected = [...new Map(['rol1', 'rol2', 'rol3', 'rol4', 'rol5'].map((n) => interaction.options.getRole(n)).filter(Boolean).map((r) => [r.id, r])).values()];
      const isOwner = interaction.user.id === interaction.guild.ownerId;
      for (const role of selected) {
        const problem = roles.roleProblem(interaction.guild, role);
        if (problem) return say(interaction, fail(`${role}: ${problem}`));
        if (!isOwner && interaction.member.roles.highest.position <= role.position) {
          return say(interaction, fail(`${role} rolü sizin en yüksek rolünüzle aynı ya da daha yüksek.`));
        }
      }
      const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
      await channel.send({
        embeds: [
          ui.panel({
            category: 'Rol seçimi',
            title: interaction.options.getString('baslik', true),
            description: `${interaction.options.getString('aciklama') ?? 'Almak ya da bırakmak istediğiniz rolün butonuna basın.'}\n\n${selected.map((r) => `${r}`).join('\n')}`,
          }),
        ],
        components: [
          new ActionRowBuilder().addComponents(selected.map((r) => new ButtonBuilder().setCustomId(`r:t:${r.id}`).setLabel(r.name.slice(0, 80)).setStyle(ButtonStyle.Secondary))),
        ],
      });
      return say(interaction, ok(`Rol paneli ${channel} kanalına gönderildi.`));
    },
  },
  {
    category: 'Kayıt',
    data: new SlashCommandBuilder()
      .setName('dogrulama')
      .setDescription('Butonla doğrulama paneli gönderir')
      .setDefaultMemberPermissions(P.ManageGuild)
      .addRoleOption((o) => o.setName('rol').setDescription('Doğrulanınca verilecek rol').setRequired(true))
      .addChannelOption((o) => o.setName('kanal').setDescription('Panelin gönderileceği kanal').addChannelTypes(...TEXT))
      .addStringOption((o) => o.setName('aciklama').setDescription('Panel açıklaması').setMaxLength(1000)),
    async execute(interaction) {
      const role = interaction.options.getRole('rol', true);
      const problem = roles.roleProblem(interaction.guild, role);
      if (problem) return say(interaction, fail(`${role}: ${problem}`));
      const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
      const description = interaction.options.getString('aciklama') ?? 'Kuralları kabul edip doğrulanmak için butona bas.';
      const png = cards.banner({ category: 'Doğrulama', title: 'Doğrula', subtitle: interaction.guild.name, locale: 'tr-TR' });
      await channel.send({
        embeds: [
          png
            ? ui.panel({ description, image: 'attachment://dogrulama.png' })
            : ui.panel({ category: 'Doğrulama', title: interaction.guild.name, description, thumbnail: interaction.guild.iconURL() ?? undefined }),
        ],
        files: png ? [new AttachmentBuilder(png, { name: 'dogrulama.png', description: 'Doğrulama' })] : [],
        components: [new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId(`r:v:${role.id}`).setLabel('Doğrula').setStyle(ButtonStyle.Success))],
      });
      return say(interaction, ok(`Doğrulama paneli ${channel} kanalına gönderildi. Doğrulananlara ${role} rolü verilecek.`));
    },
  },
  {
    category: 'Kayıt',
    data: new SlashCommandBuilder()
      .setName('kayit')
      .setDescription('Bir üyeyi kayıt eder (rol verir, ismini düzenler)')
      .setDefaultMemberPermissions(P.ManageRoles)
      .addUserOption((o) => o.setName('kullanici').setDescription('Kayıt edilecek üye').setRequired(true))
      .addStringOption((o) => o.setName('isim').setDescription('İsim').setRequired(true).setMaxLength(24))
      .addIntegerOption((o) => o.setName('yas').setDescription('Yaş').setMinValue(5).setMaxValue(99)),
    async execute(interaction) {
      const s = store.guild(interaction.guildId).settings;
      const member = interaction.options.getMember('kullanici');
      if (!member) return say(interaction, fail('Kullanıcı sunucuda bulunamadı.'));
      if (!s.registeredRole || !interaction.guild.roles.cache.has(s.registeredRole)) {
        return say(interaction, fail('Kayıt rolü ayarlanmamış. `/ayarlar kayit` ile ayarlayın.'));
      }
      const problem = canActOn(interaction, member);
      if (problem) return say(interaction, fail(problem));

      const name = titleCase(interaction.options.getString('isim', true));
      const age = interaction.options.getInteger('yas');
      const nick = (age ? `${name} | ${age}` : name).slice(0, 32);

      await member.roles.add(s.registeredRole, `Kayıt: ${interaction.user.tag}`);
      if (s.unregisteredRole && member.roles.cache.has(s.unregisteredRole)) await member.roles.remove(s.unregisteredRole, 'Kayıt tamamlandı').catch(() => {});
      const renamed = await member.setNickname(nick, `Kayıt: ${interaction.user.tag}`).then(() => true).catch(() => false);

      const embed = ui.panel({
        category: 'Kayıt',
        title: 'Üye kaydedildi',
        thumbnail: member.displayAvatarURL(),
        fields: [
          { name: 'Üye', value: `${member}`, inline: true },
          { name: 'İsim', value: renamed ? nick : `${name}${age ? ` | ${age}` : ''}\n${ui.subtext('Takma ad değiştirilemedi')}`, inline: true },
          { name: 'Yetkili', value: `${interaction.user}`, inline: true },
        ],
        timestamp: true,
      });
      await interaction.reply({ embeds: [embed] });
      return sendLog(interaction.guild, embed);
    },
  },
];

module.exports = commands;
