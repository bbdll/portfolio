const { Events, RESTJSONErrorCodes, Routes } = require('discord.js');

const GUILD_ID = '100000000000000010';
const GOAT_ROLE_ID = '100000000000000013';
const REASON = 'Catalogue sunucu etiketi';

const goatRole = (client) => client.guilds.cache.get(GUILD_ID)?.roles.cache.get(GOAT_ROLE_ID);

async function grantTagRole(client, member) {
  const { user, roles, pending } = member;
  const tag = user?.primary_guild;
  if (user?.bot || pending || tag?.identity_enabled !== true || tag.identity_guild_id !== GUILD_ID) return false;
  if (roles.includes(GOAT_ROLE_ID) || !goatRole(client)?.editable) return false;

  try {
    await client.rest.put(Routes.guildMemberRole(GUILD_ID, user.id, GOAT_ROLE_ID), { reason: REASON });
    return true;
  } catch (err) {
    if (err.code === RESTJSONErrorCodes.UnknownMember) return false;
    throw err;
  }
}

module.exports = [
  {
    name: Events.Raw,
    execute(client, packet) {
      // Yalnız etiket değiştiğinde discord.js'in guildMemberUpdate olayı tetiklenmeyebilir.
      if (packet.t !== 'GUILD_MEMBER_UPDATE' && packet.t !== 'GUILD_MEMBER_ADD') return;
      if (packet.d.guild_id === GUILD_ID) return grantTagRole(client, packet.d);
    },
  },
  {
    name: Events.ClientReady,
    once: true,
    async execute(client) {
      if (!client.guilds.cache.has(GUILD_ID)) return;
      if (!goatRole(client)?.editable) throw new Error('Catalogue sunucusunda goat rolü verilemiyor');

      let granted = 0;
      let failed = 0;
      let after = '0';
      while (true) {
        const query = new URLSearchParams({ limit: '1000', after });
        const members = await client.rest.get(Routes.guildMembers(GUILD_ID), { query });
        for (const member of members) {
          try {
            if (await grantTagRole(client, member)) granted++;
          } catch (err) {
            failed++;
            console.warn('[tag rolü] goat verilemedi:', err.message);
          }
        }
        if (members.length < 1000) break;
        after = members[members.length - 1].user.id;
      }
      console.log(`[tag rolü] Catalogue: ${granted} goat rolü verildi, ${failed} hata`);
    },
  },
];
