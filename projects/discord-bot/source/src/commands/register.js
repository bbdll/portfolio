const { SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const { EPHEMERAL, fail, say } = require('../utils/helpers');
const match = require('../features/match');

const RIOT_ID = /^[^#]{3,16}#[A-Za-z0-9]{2,5}$/;

/** LoL için tek komutluk kayıt: pozisyonu bir kez seç, sıraya gir; 10 kişi olunca maç kendiliğinden başlar. */
module.exports = [
  {
    category: '5v5',
    data: new SlashCommandBuilder()
      .setName('register')
      .setDescription('LoL sırasına gir. 10 kişi olunca maç başlar')
      .addStringOption((o) =>
        o
          .setName('rol')
          .setDescription('Pozisyon. Bir kez seçilir, sonra hatırlanır')
          .addChoices(...match.QUEUE_ROLES.map((r) => ({ name: r, value: r }))),
      )
      .addStringOption((o) => o.setName('riot_id').setDescription('Riot ID (Ad#TAG). İsteğe bağlı').setMaxLength(24)),

    async execute(interaction) {
      const g = store.guild(interaction.guildId);
      const uid = interaction.user.id;
      const riotId = interaction.options.getString('riot_id')?.trim();
      if (riotId && !RIOT_ID.test(riotId)) return say(interaction, fail('Riot ID şu biçimde olmalı: Ad#TAG (örnek: Faker#KR1).'));

      const role = interaction.options.getString('rol') ?? g.lolProfiles?.[uid]?.role;
      if (!role) {
        if (riotId) {
          ((g.lolProfiles ??= {})[uid] ??= {}).riotId = riotId;
          store.save();
        }
        return interaction.reply(match.rolePicker());
      }
      await interaction.deferReply({ flags: EPHEMERAL });
      return interaction.editReply({ embeds: [await match.joinQueue(interaction, role, { riotId })] });
    },
  },
  {
    category: '5v5',
    data: new SlashCommandBuilder().setName('unregister').setDescription('LoL sırasından çık'),

    async execute(interaction) {
      return say(interaction, await match.leaveQueue(interaction));
    },
  },
];
