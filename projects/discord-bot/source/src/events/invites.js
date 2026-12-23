const { Events } = require('discord.js');
const invites = require('../features/invites');
module.exports = [
  { name: Events.ClientReady, once: true, async execute(client) {
    await Promise.all([...client.guilds.cache.values()].map((guild) => invites.enqueue(guild.id, () => invites.initialize(guild))));
  } },
  { name: Events.GuildCreate, execute(client, guild) { return invites.enqueue(guild.id, () => invites.initialize(guild)); } },
  { name: Events.GuildMemberAdd, execute(client, member) { return invites.enqueue(member.guild.id, () => invites.joined(member)); } },
  { name: Events.GuildMemberRemove, execute(client, member) { return invites.enqueue(member.guild.id, () => invites.left(member)); } },
  { name: Events.InviteCreate, execute(client, invite) {
    return invites.enqueue(invite.guild.id, () => {
      const cache = invites.snapshots.get(invite.guild.id);
      if (!cache?.has(invite.code)) cache?.set(invite.code, { uses: invite.uses ?? 0, inviterId: invite.inviterId ?? invite.inviter?.id ?? null });
    });
  } },
];
