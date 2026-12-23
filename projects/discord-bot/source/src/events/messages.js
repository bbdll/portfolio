const { Events } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { unix } = require('../utils/helpers');
const leveling = require('../features/leveling');
const companion = require('../features/companion');

const NOTICE_TTL_MS = 8000;

async function notice(message, text) {
  const reply = await message.reply({ embeds: [ui.info(text)], allowedMentions: { repliedUser: false } }).catch(() => null);
  if (reply) setTimeout(() => reply.delete().catch(() => {}), NOTICE_TTL_MS);
}

module.exports = {
  name: Events.MessageCreate,
  async execute(client, message) {
    if (message.partial) await message.fetch().catch(() => null);
    if (message.author?.bot || message.system) return;
    // Özel mesaj: sohbet arkadaşı
    if (!message.inGuild()) return companion.onDirectMessage(message);
    const g = store.guild(message.guildId);

    // AFK modundan çıkış
    if (g.afk[message.author.id]) {
      delete g.afk[message.author.id];
      store.save();
      await notice(message, 'Döndün demek, AFK kapandı.');
    }

    // AFK kullanıcı etiketlendiyse bilgilendir
    for (const user of [...message.mentions.users.values()].slice(0, 3)) {
      const afk = g.afk[user.id];
      if (afk && user.id !== message.author.id) {
        await notice(message, `**${user.displayName}** şu an AFK: ${afk.reason}\n${ui.subtext(`<t:${unix(afk.since)}:R> beri`)}`);
      }
    }

    await leveling.onMessage(message);
    if (g.settings.sush?.active) await require('../features/stars').onMessage(message);
  },
};
