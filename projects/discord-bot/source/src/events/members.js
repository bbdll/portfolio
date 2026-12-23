const { AttachmentBuilder, Events } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { fillTemplate, sendLog, unix } = require('../utils/helpers');
const guard = require('../features/guard');
const cards = require('../utils/cards');
const { DEFAULT_WELCOME, DEFAULT_LEAVE } = require('../commands/settings');

const vars = (member) => ({
  user: `<@${member.id}>`,
  username: member.user.username,
  server: member.guild.name,
  count: member.guild.memberCount,
});

async function post(guild, channelId, payload) {
  const channel = channelId && guild.channels.cache.get(channelId);
  if (channel?.isTextBased()) await channel.send(payload).catch(() => {});
}

module.exports = [
  {
    name: Events.GuildMemberAdd,
    async execute(client, member) {
      const { guild } = member;
      // Guard (raid modu / hesap yaşı) üyeyi atacaksa karşılama yapma.
      if (guard.blockReason(member)) return;

      const g = store.guild(guild.id);
      const s = g.settings;

      if (s.sush?.active && !member.user.bot) {
        g.noStarUntil = Date.now() + 120000;
        store.save();
      }
      const roles = [s.autoRole, !member.user.bot && s.unregisteredRole].filter((id) => id && guild.roles.cache.has(id));
      if (roles.length) await member.roles.add(roles, 'Otomatik rol').catch(() => {});

      if (s.sush?.active && !member.user.bot) {
        await post(guild, s.sush.channels.chat, {
          content: `✦ <@${member.id}> hoş geldin! Bugün ne çiziyorsun? İlk yıldız ruhun için \`/adopt\` yazabilirsin.`,
          allowedMentions: { parse: [], users: [member.id] },
        });
      } else if (s.welcomeChannel && !s.sush?.active) {
        const message = fillTemplate(s.welcomeMessage ?? DEFAULT_WELCOME, vars(member));
        const png = await cards.welcome({
          name: member.displayName,
          avatarUrl: member.displayAvatarURL({ extension: 'png', size: 256 }),
          server: guild.name,
          count: guild.memberCount,
        });
        await post(
          guild,
          s.welcomeChannel,
          png
            ? { content: message, files: [new AttachmentBuilder(png, { name: cards.fileName('hosgeldin', png), description: `${member.displayName} sunucuya katıldı` })] }
            : {
                content: `${member}`,
                embeds: [
                  ui.panel({
                    category: guild.name,
                    title: 'Hoş geldiniz',
                    description: message,
                    thumbnail: member.displayAvatarURL({ size: 256 }),
                    color: colors.accent,
                    footerText: `Üye #${guild.memberCount}`,
                  }),
                ],
              },
        );
      }

      await sendLog(
        guild,
        ui.panel({
          category: 'Üye girişi',
          description: `${member} sunucuya katıldı.`,
          color: colors.success,
          thumbnail: member.displayAvatarURL(),
          fields: [
            { name: 'Hesap oluşturma', value: `<t:${unix(member.user.createdTimestamp)}:R>`, inline: true },
            { name: 'Üye sayısı', value: String(guild.memberCount), inline: true },
          ],
          timestamp: true,
        }),
      );
    },
  },
  {
    name: Events.GuildMemberRemove,
    async execute(client, member) {
      const { guild } = member;
      const g = store.guild(guild.id);
      const s = g.settings;
      if (s.leaveChannel && !member.user.bot) {
        await post(guild, s.leaveChannel, {
          embeds: [ui.panel({ description: fillTemplate(s.leaveMessage ?? DEFAULT_LEAVE, vars(member)), color: colors.accent })],
        });
      }
      delete g.afk[member.id];
      await sendLog(
        guild,
        ui.panel({
          category: 'Üye çıkışı',
          description: `${member.user} sunucudan ayrıldı.`,
          color: colors.warn,
          thumbnail: member.displayAvatarURL(),
          fields: member.joinedTimestamp ? [{ name: 'Katılma tarihi', value: `<t:${unix(member.joinedTimestamp)}:R>`, inline: true }] : [],
          timestamp: true,
        }),
      );
    },
  },
];
