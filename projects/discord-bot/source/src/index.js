const { Client, Collection, GatewayIntentBits, Partials, Options } = require('discord.js');
const config = require('./config');
const { loadCommands, loadEvents, loadFeatures } = require('./handler');

if (!config.token) {
  console.error('DISCORD_TOKEN bulunamadı. .env.example dosyasını .env olarak kopyalayıp token ekleyin.');
  process.exit(1);
}

const instance = require('./utils/instance');
const other = instance.runningPid();
if (other) {
  console.error(`Bot zaten çalışıyor (pid ${other}). İkinci kopya açılmadı. Arka plan servisini yönetmek için: npm run bot:restart / bot:stop`);
  process.exit(0);
}
instance.claim();

const client = new Client({
  intents: [
    GatewayIntentBits.Guilds,
    GatewayIntentBits.GuildMembers, // Developer Portal > Bot > "Server Members Intent" açık olmalı
    GatewayIntentBits.GuildMessages,
    GatewayIntentBits.MessageContent, // "Message Content Intent" açık olmalı (ticket kayıtları için)
    GatewayIntentBits.GuildVoiceStates,
    GatewayIntentBits.GuildModeration,
    GatewayIntentBits.GuildInvites,
    GatewayIntentBits.DirectMessages, // sohbet arkadaşı özel mesajlarda çalışır
  ],
  makeCache: Options.cacheWithLimits({
    ...Options.DefaultMakeCacheSettings,
    MessageManager: 50,
    PresenceManager: 0,
    GuildScheduledEventManager: 0,
  }),
  sweepers: { messages: { interval: 300, lifetime: 600 } },
  partials: [Partials.Channel], // DM kanalları önbellekte olmadığı için gerekli
  allowedMentions: { parse: ['users'], repliedUser: false },
});

client.commands = loadCommands(new Collection());
client.features = new Collection();
loadFeatures(client);
loadEvents(client);

client.on('error', (err) => console.error('[istemci] hata:', err));
client.on('warn', (msg) => console.warn('[istemci] uyarı:', msg));

process.on('unhandledRejection', (err) => console.error('[hata] unhandledRejection:', err));
process.on('uncaughtException', (err) => console.error('[hata] uncaughtException:', err));

client.login(config.token).catch((err) => {
  console.error('Giriş yapılamadı:', err.message);
  if (/disallowed intents/i.test(err.message)) {
    console.error(
      '\nDiscord Developer Portal > Uygulamanız > Bot sayfasında şu iki ayarı açıp kaydedin:\n' +
        '  • Server Members Intent\n  • Message Content Intent',
    );
  }
  process.exit(1);
});
