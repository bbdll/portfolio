/** Bot durdurulmuşken: node scripts/access-policy.js --apply [--founder=ROL_ID]
 * --apply olmadan yalnızca güncel insan üyelerinin toplu etiket erişimini denetler.
 */
require('dotenv').config({ quiet: true });
const fs = require('node:fs');
const path = require('node:path');
const { Client, Events, GatewayIntentBits, PermissionFlagsBits: P } = require('discord.js');
const store = require('../src/utils/store');
const access = require('../src/features/access-policy');
const apply = process.argv.includes('--apply');
const founderId = process.argv.find(arg => arg.startsWith('--founder='))?.slice(10);
const client = new Client({ intents: [GatewayIntentBits.Guilds, GatewayIntentBits.GuildMembers] });
const timer = setTimeout(() => { console.error('Erişim denetimi zaman aşımı'); client.destroy(); process.exitCode = 1; }, 120_000);

client.once(Events.ClientReady, async () => {
  try {
    const guild = await client.guilds.fetch(process.env.GUILD_ID);
    await guild.roles.fetch();
    await guild.channels.fetch();
    await guild.members.fetch();
    const me = guild.members.me;
    const g = store.guild(guild.id);
    const founder = guild.roles.cache.get(founderId ?? g.settings.accessPolicy?.founderRoleId);
    if (!founder || founder.managed || founder.comparePositionTo(me.roles.highest) <= 0) throw new Error('Botun üstündeki kurucu rolü --founder=ROL_ID ile seçilmeli');
    if (!founder.permissions.has(P.Administrator)) throw new Error('Kurucu rolünün yönetici yetkisi yok');
    if (apply) {
      const dir = path.join(__dirname, '..', 'data', 'backups');
      fs.mkdirSync(dir, { recursive: true });
      const backup = path.join(dir, `access-policy-${Date.now()}.json`);
      fs.writeFileSync(backup, JSON.stringify({ guildId: guild.id, accessPolicy: g.settings.accessPolicy ?? null,
        roles: guild.roles.cache.map(r => ({ id: r.id, name: r.name, permissions: r.permissions.bitfield.toString() })),
        channels: guild.channels.cache.filter(c => c.permissionOverwrites).map(c => ({ id: c.id, name: c.name, overwrites: c.permissionOverwrites.cache.map(o => ({ id: o.id, type: o.type, allow: o.allow.bitfield.toString(), deny: o.deny.bitfield.toString() })) })),
      }, null, 2));
      g.settings.accessPolicy = { founderRoleId: founder.id, lockedVoice: true, massMentions: true, founderCommands: true, founderMoves: true };
      store.flush();
      const result = await access.enforceGuild(guild);
      console.log(JSON.stringify({ applied: result, backup, founder: { id: founder.id, name: founder.name } }));
      await guild.roles.fetch();
      await guild.channels.fetch();
    }
    const unexpected = [];
    const founders = [];
    let humans = 0;
    let checked = 0;
    for (const member of guild.members.cache.values()) {
      if (member.user.bot) continue;
      humans++;
      if (access.isFounder(member)) { founders.push(member.id); continue; }
      for (const channel of guild.channels.cache.values()) {
        if (!channel.isTextBased()) continue;
        const permissions = channel.permissionsFor(member);
        checked++;
        if (permissions?.has([P.ViewChannel, P.SendMessages, P.MentionEveryone])) unexpected.push({ member: member.id, channel: channel.id });
      }
    }
    console.log(JSON.stringify({ policy: g.settings.accessPolicy, humans, founders, checkedMemberChannels: checked, unexpected }));
    if (unexpected.length) process.exitCode = 1;
  } catch (err) {
    console.error('[erişim kurulum]', err.message);
    process.exitCode = 1;
  } finally {
    clearTimeout(timer);
    client.destroy();
  }
});
client.login(process.env.DISCORD_TOKEN).catch(err => { clearTimeout(timer); console.error(err.message); client.destroy(); process.exitCode = 1; });
