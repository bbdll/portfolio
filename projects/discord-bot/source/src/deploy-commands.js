/** `npm run deploy`: botu çalıştırmadan slash komutlarını Discord'a kaydeder. */
const { Collection, REST, Routes } = require('discord.js');
const config = require('./config');
const { commandBody, loadCommands } = require('./handler');

(async () => {
  if (!config.token) {
    console.error('DISCORD_TOKEN bulunamadı (.env).');
    process.exit(1);
  }
  const commands = loadCommands(new Collection());
  const body = commandBody(commands, Boolean(config.guildId));
  const rest = new REST().setToken(config.token);
  const app = await rest.get(Routes.currentApplication());
  const route = config.guildId ? Routes.applicationGuildCommands(app.id, config.guildId) : Routes.applicationCommands(app.id);
  await rest.put(route, { body });
  if (config.guildId) {
    for (const command of commands.values()) if (command.global) await rest.post(Routes.applicationCommands(app.id), { body: command.data.toJSON() });
  }
  console.log(`${body.length} komut ${config.guildId ? `sunucuya (${config.guildId})` : 'global olarak'} kaydedildi.`);
})().catch((err) => {
  console.error('Komutlar kaydedilemedi:', err);
  process.exit(1);
});
