const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { fail, formatDuration, ok, parseDuration, say, unix } = require('../utils/helpers');
const giveaways = require('../features/giveaways');

const MAX_DURATION_MS = 30 * 86_400_000;

const handlers = {
  async baslat(interaction) {
    const prize = interaction.options.getString('odul', true);
    const duration = parseDuration(interaction.options.getString('sure', true));
    if (!duration) return say(interaction, fail('Süre biçimi geçersiz. Örnek: `30m`, `2h`, `1d`.'));
    if (duration < 10_000 || duration > MAX_DURATION_MS) return say(interaction, fail('Süre 10 saniye ile 30 gün arasında olmalı.'));
    const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
    const me = interaction.guild.members.me;
    if (!channel.permissionsFor(me).has([P.SendMessages, P.EmbedLinks])) return say(interaction, fail(`${channel} kanalına mesaj gönderemiyorum.`));

    const gw = {
      channelId: channel.id,
      prize,
      endsAt: Date.now() + duration,
      winners: interaction.options.getInteger('kazanan') ?? 1,
      hostId: interaction.user.id,
      roleId: interaction.options.getRole('gerekli_rol')?.id ?? null,
      entries: [],
      ended: false,
      winnerIds: [],
    };
    const message = await channel.send(giveaways.render(gw));
    store.guild(interaction.guildId).giveaways[message.id] = gw;
    store.save();
    return say(interaction, ok(`Çekiliş başlatıldı: ${message.url}\n${ui.subtext(`Süre: ${formatDuration(duration)}`)}`));
  },

  async bitir(interaction) {
    const id = interaction.options.getString('mesaj_id', true).trim();
    const gw = store.guild(interaction.guildId).giveaways[id];
    if (!gw || gw.ended) return say(interaction, fail('Bu ID ile devam eden bir çekiliş bulunamadı.'));
    await interaction.deferReply({ flags: 64 });
    await giveaways.finish(interaction.client, interaction.guildId, id);
    return interaction.editReply({ embeds: [ok('Çekiliş sonlandırıldı.')] });
  },

  async yeniden(interaction) {
    const id = interaction.options.getString('mesaj_id', true).trim();
    const gw = store.guild(interaction.guildId).giveaways[id];
    if (!gw?.ended) return say(interaction, fail('Bu ID ile sona ermiş bir çekiliş bulunamadı.'));
    await interaction.deferReply({ flags: 64 });
    await giveaways.finish(interaction.client, interaction.guildId, id, { reroll: true });
    return interaction.editReply({ embeds: [ok('Yeni kazanan seçildi.')] });
  },

  async liste(interaction) {
    const g = store.guild(interaction.guildId);
    const active = Object.entries(g.giveaways).filter(([, gw]) => !gw.ended);
    const body = active.length
      ? active.map(([id, gw]) => `**${gw.prize}**  <#${gw.channelId}>\n${ui.subtext(`<t:${unix(gw.endsAt)}:R> • ${gw.entries.length} katılımcı • ID ${id}`)}`).join('\n\n')
      : 'Devam eden çekiliş yok.';
    return say(interaction, ui.panel({ category: 'Çekiliş', title: 'Aktif çekilişler', description: body }));
  },
};

module.exports = {
  category: 'Çekiliş',
  data: new SlashCommandBuilder()
    .setName('cekilis')
    .setDescription('Çekiliş sistemi')
    .setDefaultMemberPermissions(P.ManageGuild)
    .addSubcommand((s) =>
      s
        .setName('baslat')
        .setDescription('Yeni çekiliş başlat')
        .addStringOption((o) => o.setName('odul').setDescription('Ödül').setRequired(true).setMaxLength(200))
        .addStringOption((o) => o.setName('sure').setDescription('Süre (örn. 30m, 2h, 1d)').setRequired(true))
        .addIntegerOption((o) => o.setName('kazanan').setDescription('Kazanan sayısı (varsayılan 1)').setMinValue(1).setMaxValue(20))
        .addChannelOption((o) => o.setName('kanal').setDescription('Çekilişin yapılacağı kanal').addChannelTypes(ChannelType.GuildText, ChannelType.GuildAnnouncement))
        .addRoleOption((o) => o.setName('gerekli_rol').setDescription('Katılmak için gereken rol')),
    )
    .addSubcommand((s) =>
      s.setName('bitir').setDescription('Çekilişi hemen bitir').addStringOption((o) => o.setName('mesaj_id').setDescription('Çekiliş mesajının ID değeri').setRequired(true)),
    )
    .addSubcommand((s) =>
      s.setName('yeniden').setDescription('Biten çekiliş için yeni kazanan seç').addStringOption((o) => o.setName('mesaj_id').setDescription('Çekiliş mesajının ID değeri').setRequired(true)),
    )
    .addSubcommand((s) => s.setName('liste').setDescription('Devam eden çekilişleri listele')),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
