const fs = require('node:fs');
const path = require('node:path');
const { InteractionContextType, PermissionFlagsBits: P } = require('discord.js');
const { FOUNDER_COMMANDS } = require('./features/access-policy');

const jsFiles = (dir) =>
  fs
    .readdirSync(dir)
    .filter((f) => f.endsWith('.js') && f !== 'index.js')
    .map((f) => path.join(dir, f));

/** src/commands altındaki tüm komutları verilen Collection'a yükler. Bir dosya tek komut ya da komut dizisi export edebilir. */
function loadCommands(collection) {
  for (const file of jsFiles(path.join(__dirname, 'commands'))) {
    for (const cmd of [].concat(require(file))) {
      if (!cmd?.data || typeof cmd.execute !== 'function') {
        console.warn(`[komut] ${path.basename(file)} içinde geçersiz komut, atlandı.`);
        continue;
      }
      cmd.data.setContexts(...(cmd.dm ? [InteractionContextType.Guild, InteractionContextType.BotDM] : [InteractionContextType.Guild]));
      const name = cmd.data.name;
      if (FOUNDER_COMMANDS.has(name)) cmd.data.setDefaultMemberPermissions(P.Administrator);
      if (collection.has(name)) throw new Error(`"${name}" isminde iki komut var (${path.basename(file)}).`);
      collection.set(name, cmd);
    }
  }
  return collection;
}

/**
 * Discord'a gönderilecek komut gövdesi. `contexts` / `integration_types` yalnızca global komutlarda geçerlidir;
 * sunucuya özel (guild) kayıtta alan çıkarılır (zaten sunucu içi komutlardır).
 */
function commandBody(commands, guildScoped) {
  return [...commands.values()].map((c) => {
    const json = c.data.toJSON();
    if (guildScoped) {
      delete json.contexts;
      delete json.integration_types;
    }
    return json;
  });
}

function loadEvents(client) {
  for (const file of jsFiles(path.join(__dirname, 'events'))) {
    for (const event of [].concat(require(file))) {
      const run = async (...args) => {
        try {
          await event.execute(client, ...args);
        } catch (err) {
          console.error(`[olay] ${event.name} hatası:`, err);
        }
      };
      client[event.once ? 'once' : 'on'](event.name, run);
    }
  }
}

function loadFeatures(client) {
  for (const feature of require('./features')) {
    if (feature.prefix) client.features.set(feature.prefix, feature);
  }
}

module.exports = { loadCommands, loadEvents, loadFeatures, commandBody };
