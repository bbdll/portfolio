const { Events } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const j2c = require('../features/j2c');

function describe(oldState, newState) {
  const member = newState.member ?? oldState.member;
  if (!oldState.channelId && newState.channelId) return { text: `${member} **${newState.channel?.name ?? newState.channelId}** kanalına katıldı.`, color: colors.success };
  if (oldState.channelId && !newState.channelId) return { text: `${member} **${oldState.channel?.name ?? oldState.channelId}** kanalından ayrıldı.`, color: colors.error };
  if (oldState.channelId !== newState.channelId) {
    return { text: `${member} **${oldState.channel?.name ?? oldState.channelId}** kanalından **${newState.channel?.name ?? newState.channelId}** kanalına geçti.`, color: colors.warn };
  }
  return null;
}

module.exports = {
  name: Events.VoiceStateUpdate,
  async execute(client, oldState, newState) {
    const logChannelId = store.guild(newState.guild.id).settings.voiceLogChannel;
    const info = logChannelId && describe(oldState, newState);
    await j2c.onVoiceStateUpdate(oldState, newState);
    if (!info) return;
    const channel = newState.guild.channels.cache.get(logChannelId);
    await channel?.send({ embeds: [ui.panel({ description: info.text, color: info.color, timestamp: true })] }).catch(() => {});
  },
};
