const { ChannelType, Events } = require('discord.js');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { sendLog } = require('../utils/helpers');

const trim = (text, max = 1000) => (text.length > max ? `${text.slice(0, max - 1)}…` : text);

const typeName = (channel) =>
  ({
    [ChannelType.GuildText]: 'Yazı kanalı',
    [ChannelType.GuildVoice]: 'Ses kanalı',
    [ChannelType.GuildCategory]: 'Kategori',
    [ChannelType.GuildAnnouncement]: 'Duyuru kanalı',
    [ChannelType.GuildStageVoice]: 'Sahne kanalı',
    [ChannelType.GuildForum]: 'Forum kanalı',
  })[channel.type] ?? 'Kanal';

// J2C odaları ve 5v5 takım kanalları sürekli açılıp kapandığı için günlüğü doldurmasın.
const isTempRoom = (channel) => channel.isVoiceBased() && /^(🔊|🔵|🔴) /.test(channel.name);

module.exports = [
  {
    name: Events.GuildBanAdd,
    execute: (client, ban) =>
      sendLog(
        ban.guild,
        ui.panel({
          category: 'Yasaklama',
          description: `${ban.user} yasaklandı.${ban.reason ? `\n**Sebep:** ${ban.reason}` : ''}`,
          color: colors.error,
          thumbnail: ban.user.displayAvatarURL(),
          timestamp: true,
        }),
      ),
  },
  {
    name: Events.GuildBanRemove,
    execute: (client, ban) =>
      sendLog(ban.guild, ui.panel({ category: 'Yasak kaldırıldı', description: `${ban.user} kullanıcısının yasağı kaldırıldı.`, color: colors.success, thumbnail: ban.user.displayAvatarURL(), timestamp: true })),
  },
  {
    name: Events.ChannelCreate,
    execute: (client, channel) =>
      channel.guild && !isTempRoom(channel) && sendLog(channel.guild, ui.panel({ category: 'Kanal oluşturuldu', description: `${channel} • ${typeName(channel)}`, color: colors.success, timestamp: true })),
  },
  {
    name: Events.ChannelDelete,
    execute: (client, channel) =>
      channel.guild && !channel.isThread() && !isTempRoom(channel) && sendLog(channel.guild, ui.panel({ category: 'Kanal silindi', description: `**#${channel.name}** • ${typeName(channel)}`, color: colors.error, timestamp: true })),
  },
  {
    name: Events.GuildRoleCreate,
    execute: (client, role) => sendLog(role.guild, ui.panel({ category: 'Rol oluşturuldu', description: `${role}`, color: colors.success, timestamp: true })),
  },
  {
    name: Events.GuildRoleDelete,
    execute: (client, role) => sendLog(role.guild, ui.panel({ category: 'Rol silindi', description: `**@${role.name}**`, color: colors.error, timestamp: true })),
  },
  {
    name: Events.MessageDelete,
    async execute(client, message) {
      if (!message.guild || message.partial || message.author?.bot) return;
      if (!message.content && !message.attachments.size) return;
      await sendLog(
        message.guild,
        ui.panel({
          category: 'Mesaj silindi',
          color: colors.error,
          description: message.content ? trim(message.content, 1800) : undefined,
          fields: [
            { name: 'Yazan', value: `${message.author}`, inline: true },
            { name: 'Kanal', value: `${message.channel}`, inline: true },
            ...(message.attachments.size ? [{ name: 'Ekler', value: String(message.attachments.size), inline: true }] : []),
          ],
          timestamp: true,
        }),
      );
    },
  },
  {
    name: Events.MessageUpdate,
    async execute(client, oldMessage, newMessage) {
      if (!newMessage.guild || oldMessage.partial || newMessage.author?.bot) return;
      if (oldMessage.content === newMessage.content) return;
      await sendLog(
        newMessage.guild,
        ui.panel({
          category: 'Mesaj düzenlendi',
          color: colors.warn,
          description: `[Mesaja git](${newMessage.url})`,
          fields: [
            { name: 'Önce', value: trim(oldMessage.content || '—') },
            { name: 'Sonra', value: trim(newMessage.content || '—') },
            { name: 'Yazan', value: `${newMessage.author}`, inline: true },
            { name: 'Kanal', value: `${newMessage.channel}`, inline: true },
          ],
          timestamp: true,
        }),
      );
    },
  },
];
