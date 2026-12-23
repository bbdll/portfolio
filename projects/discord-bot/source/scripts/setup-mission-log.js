require('dotenv').config({ quiet: true });
const { Client, GatewayIntentBits, Events } = require('discord.js');
const store = require('../src/utils/store');
const logs = require('../src/features/mission-log');
const client = new Client({ intents: [GatewayIntentBits.Guilds] });
const timeout = setTimeout(() => { client.destroy();process.exit(1); }, 60000);
client.once(Events.ClientReady, async () => {
 try {
  const guild = await client.guilds.fetch(process.env.GUILD_ID);
  const channel = await logs.install(guild);store.flush();
  console.log('MISSION LOG READY', channel.url);
 } catch (err) { console.error(err.message);process.exitCode = 1; }
 finally { clearTimeout(timeout);client.destroy(); }
});
client.login(process.env.DISCORD_TOKEN).catch(err => {console.error(err.message);clearTimeout(timeout);process.exitCode = 1;});
