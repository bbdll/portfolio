const { AttachmentBuilder, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { fail, say } = require('../utils/helpers');
const leveling = require('../features/leveling');
const cards = require('../utils/cards');
const pager = require('../features/pager');

const commands = [
  {
    category: 'Seviye',
    data: new SlashCommandBuilder()
      .setName('rank')
      .setDescription('Seviye kartını gösterir')
      .addUserOption((o) => o.setName('kullanici').setDescription('Kimin kartı? (varsayılan: siz)')),
    async execute(interaction) {
      const user = interaction.options.getUser('kullanici') ?? interaction.user;
      if (user.bot) return say(interaction, fail('Botların leveli yok kanka.'));
      const g = store.guild(interaction.guildId);
      const e = g.levels[user.id];
      if (!e?.totalXp) return say(interaction, fail(`${user} daha hiç XP kasmamış.`));
      const position = leveling.ranking(g).findIndex(([id]) => id === user.id) + 1;
      const need = leveling.needed(e.level);

      const card = await (async () => {
        if (!cards.available()) return null;
        await interaction.deferReply();
        return cards.rank({
          name: user.displayName,
          avatarUrl: user.displayAvatarURL({ extension: 'png', size: 256 }),
          level: e.level,
          xp: e.xp,
          need,
          position,
          totalXp: e.totalXp,
          messages: e.total,
          voiceMin: e.voiceMin,
        });
      })();
      if (card) {
        const file = new AttachmentBuilder(card, { name: 'rank.png', description: `${user.displayName} seviye kartı: seviye ${e.level}, sıra ${position}` });
        return interaction.editReply({ files: [file] });
      }
      const send = interaction.deferred ? (p) => interaction.editReply(p) : (p) => interaction.reply(p);
      return send({
        embeds: [
          ui.panel({
            category: 'Seviye',
            title: user.displayName,
            thumbnail: user.displayAvatarURL({ size: 256 }),
            color: colors.gold,
            description: `${ui.bar(e.xp / need, 14)}\n${ui.subtext(`${ui.num(e.xp)} / ${ui.num(need)} XP`)}`,
            fields: [
              { name: 'Level', value: String(e.level), inline: true },
              { name: 'Rank', value: `#${position}`, inline: true },
              { name: 'Total XP', value: ui.num(e.totalXp), inline: true },
              { name: 'Messages', value: ui.num(e.total), inline: true },
              { name: 'Voice', value: `${ui.num(e.voiceMin)} min`, inline: true },
            ],
          }),
        ],
        allowedMentions: { parse: [] },
      });
    },
  },
  {
    category: 'Seviye',
    data: new SlashCommandBuilder().setName('seviye-siralama').setDescription('Sunucunun seviye sıralaması'),
    execute: (interaction) => pager.reply(interaction, 'lvl'),
  },
];

module.exports = commands;
