const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { fail, ok, say } = require('../utils/helpers');
const tickets = require('../features/tickets');

const MEMBER_PERMS = { ViewChannel: true, SendMessages: true, ReadMessageHistory: true, AttachFiles: true, EmbedLinks: true };

const staffOnly = (interaction, ticket) => {
  const g = store.guild(interaction.guildId);
  if (!ticket) {
    say(interaction, fail('Bu komut yalnızca ticket kanallarında kullanılabilir.'));
    return false;
  }
  if (!tickets.isStaff(interaction, g.settings)) {
    say(interaction, fail('Bu komutu yalnızca ticket yetkilileri kullanabilir.'));
    return false;
  }
  return true;
};

const handlers = {
  async panel(interaction) {
    if (!interaction.memberPermissions.has(P.ManageGuild)) return say(interaction, fail('Bu komut için **Sunucuyu Yönet** yetkisi gerekiyor.'));
    const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
    await channel.send(
      await tickets.panelPayload(interaction.guild, {
        title: interaction.options.getString('baslik') ?? undefined,
        description: interaction.options.getString('aciklama') ?? undefined,
      }),
    );
    return say(interaction, ok(`Ticket paneli ${channel} kanalına gönderildi.`));
  },

  async ekle(interaction) {
    const g = store.guild(interaction.guildId);
    if (!staffOnly(interaction, g.tickets[interaction.channelId])) return;
    const user = interaction.options.getUser('kullanici', true);
    await interaction.channel.permissionOverwrites.edit(user.id, MEMBER_PERMS);
    return say(interaction, ok(`${user} talebe eklendi.`));
  },

  async cikar(interaction) {
    const g = store.guild(interaction.guildId);
    const t = g.tickets[interaction.channelId];
    if (!staffOnly(interaction, t)) return;
    const user = interaction.options.getUser('kullanici', true);
    if (user.id === t.ownerId) return say(interaction, fail('Talep sahibi talepten çıkarılamaz.'));
    await interaction.channel.permissionOverwrites.delete(user.id);
    return say(interaction, ok(`${user} talepten çıkarıldı.`));
  },
};

module.exports = {
  category: 'Ticket',
  data: new SlashCommandBuilder()
    .setName('ticket')
    .setDescription('Destek talebi sistemi')
    .addSubcommand((s) =>
      s
        .setName('panel')
        .setDescription('Talep oluşturma panelini gönder')
        .addChannelOption((o) => o.setName('kanal').setDescription('Panelin gönderileceği kanal').addChannelTypes(ChannelType.GuildText, ChannelType.GuildAnnouncement))
        .addStringOption((o) => o.setName('baslik').setDescription('Panel başlığı').setMaxLength(100))
        .addStringOption((o) => o.setName('aciklama').setDescription('Panel açıklaması').setMaxLength(1000)),
    )
    .addSubcommand((s) => s.setName('ekle').setDescription('Talebe bir kullanıcı ekle').addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true)))
    .addSubcommand((s) => s.setName('cikar').setDescription('Talepten bir kullanıcıyı çıkar').addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
