const { Events } = require('discord.js');
const guard = require('../features/guard');

const wire = (name, handler) => ({ name, execute: (client, ...args) => handler(...args) });

module.exports = [
  wire(Events.ChannelCreate, guard.onChannelCreate),
  wire(Events.ChannelDelete, guard.onChannelDelete),
  wire(Events.ChannelUpdate, (_old, channel) => guard.trackChannel(channel)),
  wire(Events.GuildRoleCreate, guard.onRoleCreate),
  wire(Events.GuildRoleDelete, guard.onRoleDelete),
  wire(Events.GuildRoleUpdate, guard.onRoleUpdate),
  wire(Events.GuildMemberUpdate, guard.onMemberUpdate),
  wire(Events.WebhooksUpdate, guard.onWebhooksUpdate),
  wire(Events.GuildUpdate, guard.onGuildUpdate),
  wire(Events.GuildBanAdd, guard.onBanAdd),
  wire(Events.GuildMemberRemove, guard.onMemberRemove),
  wire(Events.GuildMemberAdd, guard.onMemberAdd),
  { name: Events.ClientReady, once: true, execute: (client) => guard.seed(client) },
];
