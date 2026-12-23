/**
 * `npm run setup`: botu Discord'a bağlar ve .env'deki GUILD_ID sunucusunu /kurulum ile aynı şekilde kurar
 * (günlükler, özel odalar, 5v5 + LoL sırası, level kanalı, ticket, karşılama). Tekrar çalıştırılabilir, kurulu bölümleri atlar.
 * Ticket için yetkili rol olarak Yönetici ya da Sunucuyu Yönet yetkili en üst rol seçilir.
 * Tek işlik seçenekler (kanallara dokunmadan yalnızca istenen iş yapılır, birlikte kullanılabilir):
 *   --guard              guard'ı açar, Yönetici yetkili rolleri güvenli listeye ekler
 *   --ranks              LoL ve Valorant rank rollerini gerçek merdivene göre kurar/günceller, oyuncuların rollerini ELO'ya göre ayarlar
 *   --autorole=ROL_ADI   sunucuya giren herkese verilecek otomatik rolü ayarlar
 * Bot (npm start) açıkken çalıştırmayın: ikisi aynı veri dosyasına yazar.
 */
const { Client, Events, GatewayIntentBits, PermissionFlagsBits: P } = require('discord.js');
const config = require('../src/config');
const store = require('../src/utils/store');
const setup = require('../src/commands/setup');
const guard = require('../src/features/guard');
const match = require('../src/features/match');

const plain = (guild, text) =>
  String(text)
    .replace(/<#(\d+)>/g, (_, id) => `#${guild.channels.cache.get(id)?.name ?? id}`)
    .replace(/<@&(\d+)>/g, (_, id) => `@${guild.roles.cache.get(id)?.name ?? id}`)
    .replace(/^-# /gm, '  ');

(async () => {
  if (!config.token) throw new Error('DISCORD_TOKEN bulunamadı (.env).');
  const running = require('../src/utils/instance').runningPid();
  if (running) throw new Error(`bot çalışıyor (pid ${running}). Önce durdurun: npm run bot:stop, kurulumdan sonra: npm run bot:start`);
  const client = new Client({ intents: [GatewayIntentBits.Guilds] });
  const ready = new Promise((resolve) => client.once(Events.ClientReady, resolve));
  await client.login(config.token);
  await ready;

  const invite = `https://discord.com/oauth2/authorize?client_id=${client.user.id}&permissions=8&scope=bot+applications.commands`;
  const guild = config.guildId ? await client.guilds.fetch(config.guildId).catch(() => null) : client.guilds.cache.first();
  if (!guild) {
    console.error(`Bot ${config.guildId ? `GUILD_ID (${config.guildId}) sunucusunda` : 'hiçbir sunucuda'} değil. Önce bu bağlantıyla ekleyin:\n${invite}`);
    await client.destroy();
    process.exit(1);
  }
  await Promise.all([guild.channels.fetch(), guild.roles.fetch()]);
  const me = await guild.members.fetchMe();
  console.log(`Sunucu: ${guild.name}  ·  bot: ${client.user.tag}`);
  if (!me.permissions.has(P.Administrator)) {
    console.warn('Uyarı: botun Yönetici yetkisi yok. Kanal açma ve guard için rolüne Yönetici verin ve rolü en üste taşıyın.');
  }

  const staffRole =
    guild.roles.cache
      .filter((r) => !r.managed && r.id !== guild.id && (r.permissions.has(P.Administrator) || r.permissions.has(P.ManageGuild)))
      .sort((a, b) => b.position - a.position)
      .first() ?? null;
  if (!process.argv.includes('--guard')) console.log(staffRole ? `Ticket yetkili rolü: @${staffRole.name}` : 'Yönetici rolü bulunamadı, ticket kurulumu atlanacak.');

  const guardOnly = process.argv.includes('--guard');
  const ranks = process.argv.includes('--ranks');
  const autoRoleName = process.argv.find((a) => a.startsWith('--autorole='))?.slice('--autorole='.length);
  if (!guardOnly && !ranks && !autoRoleName) {
    const result = await setup.run(guild, { staffRole });
    for (const [name, value] of result) console.log(`\n• ${name}\n  ${plain(guild, value).replace(/\n/g, '\n  ')}`);
  }

  if (guardOnly) {
    const cfg = guard.config(guild.id);
    cfg.enabled = true;
    const added = guard.trustAdminRoles(guild);
    const trusted = cfg.whitelistRoles.map((id) => `@${guild.roles.cache.get(id)?.name ?? id}`);
    console.log(`\n• Guard\n  Açıldı. Ceza: ${guard.PUNISHMENTS[cfg.punishment]}. Sunucu sahibi ve bot her zaman muaf.`);
    console.log(`  Güvenli roller: ${trusted.join(', ') || 'yok'}${added.length ? ` (yeni eklenen: ${added.length})` : ''}`);
    const bots = guild.roles.cache.filter((r) => r.managed && r.tags?.botId && r.tags.botId !== client.user.id && r.permissions.has(P.Administrator));
    if (bots.size) console.log(`  Not: Yönetici yetkili başka botlar var (${bots.map((r) => r.name).join(', ')}). Kanal/rol işlemi yapıyorlarsa /guard guvenli-ekle ile ekleyin.`);
    const above = guard.untrustedRolesAbove(guild);
    if (above.length) {
      console.warn(`  Uyarı: bot rolünün üstünde güvenli listede olmayan roller var (${above.map((r) => `@${r.name}`).join(', ')}). Bot rolünü bunların üstüne taşıyın ya da rolleri güvenli listeye ekleyin.`);
    }
    store.save();
  }

  if (ranks) {
    const g = store.guild(guild.id);
    for (const game of ['lol', 'valorant']) {
      const result = await match.ensureRankRoles(guild, g, game);
      store.save();
      const synced = await match.resyncRankRoles(guild, g, game);
      const parts = [`${result.created.length} yeni`, `${result.updated.length} güncellendi`, `${result.removed.length} silindi`];
      console.log(`\n• ${match.GAMES[game].full} rank rolleri: ${parts.join(', ')} · ${synced} oyuncu ayarlandı`);
      console.log(`  ${match.LADDERS[game].map((t) => t.name).join(' < ')}`);
    }
  }

  if (autoRoleName) {
    const role = guild.roles.cache.find((r) => r.name.toLocaleLowerCase('tr-TR') === autoRoleName.toLocaleLowerCase('tr-TR'));
    if (!role) console.error(`\n• Otorol: "${autoRoleName}" adında rol bulunamadı.`);
    else if (role.managed || role.id === guild.id) console.error(`\n• Otorol: @${role.name} bot ya da @everyone rolü, seçilemez.`);
    else if (role.position >= me.roles.highest.position) console.error(`\n• Otorol: @${role.name} botun rolünden yukarıda, bot veremez. Bot rolünü onun üstüne taşıyın.`);
    else {
      store.guild(guild.id).settings.autoRole = role.id;
      store.save();
      console.log(`\n• Otorol: sunucuya giren herkese @${role.name} verilecek.`);
    }
  }
  store.flush();
  await client.destroy();
  console.log('\nKurulum bitti. Botu başlatmak için: npm start');
})().catch((err) => {
  console.error('Kurulum yapılamadı:', err.message);
  if (/disallowed intents/i.test(err.message)) console.error('Developer Portal > Bot sayfasında Server Members ve Message Content intent ayarlarını açın.');
  process.exit(1);
});
