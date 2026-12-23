const { ChannelType, PermissionFlagsBits, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const { embed, fail, ok, say } = require('../utils/helpers');

const handlers = {
  async kur(interaction) {
    const g = store.guild(interaction.guildId);
    const guild = interaction.guild;
    await interaction.deferReply({ flags: 64 });

    let category = interaction.options.getChannel('kategori');
    let channel = interaction.options.getChannel('kanal');
    const limit = interaction.options.getInteger('limit') ?? 0;
    const template = interaction.options.getString('isim_sablonu')?.trim() || undefined;

    try {
      if (!channel) {
        if (!category) {
          category = await guild.channels.create({ name: '🔊 Özel Odalar', type: ChannelType.GuildCategory });
        }
        channel = await guild.channels.create({
          name: '➕ Oda Oluştur',
          type: ChannelType.GuildVoice,
          parent: category.id,
          permissionOverwrites: [{ id: guild.roles.everyone.id, deny: [PermissionFlagsBits.Speak] }],
        });
      }
    } catch (err) {
      return interaction.editReply({ embeds: [fail(`Kanal oluşturamadım: ${err.message}\nBotun **Kanalları Yönet** yetkisi olmalı.`)] });
    }

    g.j2cCreators[channel.id] = { categoryId: category?.id ?? channel.parentId ?? null, limit, template };
    store.save();
    return interaction.editReply({
      embeds: [ok(`Join-to-Create hazır: ${channel}\nBu kanala giren herkese kendi odası açılır. Odalar ${category ?? 'kanalın kategorisinde'} açılacak.`)],
    });
  },

  async kaldir(interaction) {
    const channel = interaction.options.getChannel('kanal', true);
    const g = store.guild(interaction.guildId);
    if (!g.j2cCreators[channel.id]) return say(interaction, fail('Bu kanal bir J2C kanalı değil.'));
    delete g.j2cCreators[channel.id];
    store.save();
    return say(interaction, ok(`${channel} artık J2C kanalı değil. (Kanal silinmedi, isterseniz kendiniz silebilirsiniz.)`));
  },

  async liste(interaction) {
    const g = store.guild(interaction.guildId);
    const creators = Object.keys(g.j2cCreators);
    const rooms = Object.entries(g.j2cRooms);
    return say(
      interaction,
      embed(
        [
          `**J2C kanalları:** ${creators.length ? creators.map((id) => `<#${id}>`).join(', ') : 'yok'}`,
          `**Açık odalar (${rooms.length}):** ${rooms.map(([id, r]) => `<#${id}> (<@${r.ownerId}>)`).join(', ') || 'yok'}`,
        ].join('\n'),
      ),
    );
  },
};

module.exports = {
  category: 'J2C',
  data: new SlashCommandBuilder()
    .setName('j2c')
    .setDescription('Join-to-Create (kendi odanı kur) sistemi')
    .setDefaultMemberPermissions(PermissionFlagsBits.ManageChannels)
    .addSubcommand((s) =>
      s
        .setName('kur')
        .setDescription('J2C kanalı oluştur (ya da var olan bir ses kanalını J2C yap)')
        .addChannelOption((o) => o.setName('kanal').setDescription('Var olan bir ses kanalı (boşsa yenisi açılır)').addChannelTypes(ChannelType.GuildVoice))
        .addChannelOption((o) => o.setName('kategori').setDescription('Odaların açılacağı kategori').addChannelTypes(ChannelType.GuildCategory))
        .addIntegerOption((o) => o.setName('limit').setDescription('Açılan odalara varsayılan kullanıcı limiti (0 = sınırsız)').setMinValue(0).setMaxValue(99))
        .addStringOption((o) => o.setName('isim_sablonu').setDescription('Oda adı şablonu: {user} kullanıcı adının yerine geçer (örn. 🔊 {user})').setMaxLength(60)),
    )
    .addSubcommand((s) =>
      s
        .setName('kaldir')
        .setDescription('Bir kanalı J2C olmaktan çıkar')
        .addChannelOption((o) => o.setName('kanal').setDescription('J2C kanalı').setRequired(true).addChannelTypes(ChannelType.GuildVoice)),
    )
    .addSubcommand((s) => s.setName('liste').setDescription('J2C kanallarını ve açık odaları göster')),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
