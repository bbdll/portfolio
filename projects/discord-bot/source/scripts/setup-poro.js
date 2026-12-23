require('dotenv').config({ quiet: true });
const { Client, GatewayIntentBits, Events } = require('discord.js');
const store = require('../src/utils/store');
const poro = require('../src/features/poro');
const client = new Client({ intents: [GatewayIntentBits.Guilds] });
const timeout = setTimeout(() => { console.error('Poro setup timed out'); client.destroy(); process.exit(1); }, 60_000);
client.once(Events.ClientReady, async () => {
  try {
    if (!process.env.GUILD_ID) throw Error('GUILD_ID required');
    const guild = await client.guilds.fetch(process.env.GUILD_ID);
    console.log('PORO READY', await poro.install(guild));
    store.flush();
  } catch (err) { console.error(err.message); process.exitCode = 1; }
  finally { clearTimeout(timeout); client.destroy(); }
});
client.login(process.env.DISCORD_TOKEN).catch((err) => { console.error(err.message); clearTimeout(timeout); client.destroy(); process.exitCode = 1; });
