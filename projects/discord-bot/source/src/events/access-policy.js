const { Events } = require('discord.js');
const access = require('../features/access-policy');

const changed = (item) => item.guild && access.enforceGuild(item.guild);

module.exports = [
  { name: Events.ClientReady, once: true, async execute(client) {
    for (const guild of client.guilds.cache.values()) {
      if (access.config(guild).founderMoves) await access.fetchMoves(guild, true);
      const result = await access.enforceGuild(guild);
      if (access.config(guild).massMentions) console.log(`[erişim] ${guild.name}: ses kilidi ve kurucu etiket koruması açık (${result.roles} rol, ${result.overwrites} kanal izni düzeltildi)`);
    }
  } },
  { name: Events.Raw, execute(client, packet) {
    if (packet.t !== 'GUILD_AUDIT_LOG_ENTRY_CREATE') return;
    const guild = client.guilds.cache.get(packet.d.guild_id);
    if (guild && access.config(guild).founderMoves) access.recordMoves(guild, [packet.d]);
  } },
  { name: Events.GuildRoleCreate, execute: (_client, role) => changed(role) },
  { name: Events.GuildRoleUpdate, execute: (_client, _old, role) => changed(role) },
  { name: Events.ChannelCreate, execute: (_client, channel) => changed(channel) },
  { name: Events.ChannelUpdate, execute: (_client, _old, channel) => changed(channel) },
  { name: Events.MessageCreate, execute: (_client, message) => access.onMessage(message) },
  { name: Events.MessageUpdate, execute: (_client, _old, message) => access.onMessage(message) },
];
