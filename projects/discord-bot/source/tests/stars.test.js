const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const { ChannelType, Collection, PermissionsBitField, PermissionFlagsBits: P } = require('discord.js');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sush-'));
process.env.BOT_DB_FILE = path.join(dir, 'db.json');
process.env.GUILD_ID = 'sush-test';
const store = require('../src/utils/store');
const { loadCommands, loadFeatures } = require('../src/handler');
const { account, money } = require('../src/features/economy');
const stars = require('../src/features/stars');
const client = { commands: loadCommands(new Collection()), features: new Collection() };
loadFeatures(client);
const g = store.guild(process.env.GUILD_ID);
const album = uid => stars.book(g, uid);
let guild, chat, market, sent, serial = 0;
function channel(id) {
  const messages = new Map();
  const c = {
    id, guildId: guild.id, type: ChannelType.GuildText, isTextBased: () => true,
    permissionsFor: () => new PermissionsBitField(P.Administrator), permissionOverwrites: { cache: new Collection() },
    messages: { fetch: async key => messages.get(key) },
    async send(payload) {
      const msg = { id: String(++serial), author: guild.members.me, payload, async edit(p) { this.payload = p; return this; } };
      sent.push(msg);
      messages.set(msg.id, msg);
      return msg;
    },
  };
  guild.channels.cache.set(id, c);
  return c;
}
function interaction(uid = 'a', opts = {}) {
  const save = async p => {
    for (const item of [...(p.embeds ?? []), ...(p.components ?? [])]) item.toJSON();
    i.result = p;
    if (p.withResponse) return { resource: { message: i.message } };
    return p;
  };
  const i = {
    id: String(++serial), guild, guildId: guild.id, channel: chat, channelId: chat.id, client, user: { id: uid, displayName: uid },
    member: { roles: { cache: new Collection() } }, message: { id: 'msg', createdTimestamp: Date.now() },
    options: {
      getUser: () => ({ id: opts.user ?? 'b', bot: !!opts.bot }), getMember: () => opts.member ?? {},
      getInteger: k => opts[k], getString: k => opts[k], getSubcommand: () => opts.sub ?? 'baslat',
      getChannel: k => ({ sohbet: chat, market, kanal: opts.kanal })[k], getFocused: () => opts.focus ?? '',
    },
    reply: save, editReply: save, update: save, followUp: save, respond: save,
    deferReply: async () => { i.deferred = true; }, deferUpdate: async () => { i.deferred = true; },
  };
  return i;
}
async function run(name, i = interaction()) {
  i.commandName = name;
  await client.commands.get(name).execute(i);
  return i.result;
}
const setup = opts => run('dilek-kur', interaction('a', opts));
const custom = (p, index = 0) => p.components[0].toJSON().components[index].custom_id;
async function click(id, i = interaction()) {
  const [prefix, ...parts] = id.split(':');
  await client.features.get(prefix)[i.values ? 'select' : 'button'](i, parts);
  return i.result;
}
test.beforeEach(async () => {
  for (const key of Object.keys(g)) delete g[key];
  store.guild(process.env.GUILD_ID);
  sent = [];
  const cache = new Collection();
  guild = {
    id: process.env.GUILD_ID, ownerId: 'a', channels: { cache: new Collection(), fetch: async () => {} },
    members: {
      cache: new Collection(['a', 'b', 'c'].map(id => [id, { id, displayName: id, user: { id, bot: false } }])),
      me: { id: 'bot', roles: { highest: { position: 100 } }, permissions: new PermissionsBitField(P.ManageRoles) },
      fetch: async ({ user }) => ({ user: { id: user, bot: false } }),
    },
    roles: { cache, fetch: async () => cache, async create(data) {
      assert.equal(data.permissions, 0n);
      const role = { id: `role${cache.size}`, name: data.name, position: 1,
        colors: { primaryColor: parseInt(data.colors.primaryColor.slice(1), 16) },
        async setName(name) { this.name = name; return this; }, permissions: new PermissionsBitField(0n) };
      cache.set(role.id, role);
      return role;
    } },
  };
  client.guilds = { cache: new Collection([[guild.id, guild]]) };
  client.fetchInvite = async code => { assert.equal(code, 'sush'); return { guild }; };
  chat = channel('chat'); market = channel('market');
  assert.match(await setup(), /15 renk hazır/);
});
test.after(() => { store.flush(); fs.rmSync(dir, { recursive: true, force: true }); });

test('yalnızca hedef sahibi kurar; hatalı davette ve yetki eksikliğinde yazmaz', async () => {
  delete g.settings.sush;
  guild.roles.cache.clear();
  await run('dilek-kur', interaction('b'));
  const wrong = interaction(); wrong.guild = { ...guild, id: 'other' };
  await client.commands.get('dilek-kur').execute(wrong, 'other');
  client.fetchInvite = async () => ({ guild: { id: 'other' } });
  assert.match(await setup(), /ait değil/);
  guild.members.me.permissions = new PermissionsBitField(0n);
  assert.match((await setup()).content, /Rolleri Yönet/);
  assert.equal(guild.roles.cache.size, 0);
  assert.equal(g.settings.sush, undefined);
});
test('kurulum aynı paneli günceller, tehlikeli rolü kullanmaz, eksik rolü tamamlar', async () => {
  await Promise.all([setup(), setup()]);
  assert.equal(sent.length, 1);
  assert.equal(guild.roles.cache.size, 15);
  const panel = sent[0].payload;
  assert.equal(panel.components[0].toJSON().components[0].options.length, 15);
  assert.equal(custom(panel), 'w:choose');
  guild.roles.cache.get('role2').position = 100;
  assert.match(await setup(), /kontrol/);
  assert.equal(g.settings.sush.active, false);
  guild.roles.cache.get('role2').position = 1;
  guild.roles.cache.delete('role14');
  await setup();
  assert.equal(guild.roles.cache.size, 15);
  assert.equal(g.settings.sush.active, true);
});
test('durdur: eski düğmeler çalışmaz, bakiye ve koleksiyon korunur', async () => {
  account(g, 'a').balance = 8000;
  album('a').spirits.push(0);
  const p = await run('gift', interaction('a', { ruh: 0 }));
  await setup({ sub: 'durdur' });
  assert.match((await run('adopt')).content, /açılmadı/);
  await click('w:buy:a:0');
  assert.equal(account(g, 'a').balance, 8000);
  await setup();
  await click(custom(p), interaction('b'));
  assert.deepEqual(album('a').spirits, [0]);
});
test('rehber: özel önizleme, doğrulanmış biçimde bağlantılar, canlı seviye ve ticket koşulu', async () => {
  g.levelRoles = { 5: 'role1', 20: 'role2', 45: 'deleted' };
  const p = await setup({ sub: 'rehber', instagram: '@atelier', tiktok: 'art.test' });
  assert.equal(p.flags, 64);
  assert.equal(sent.length, 1);
  const buttons = p.components[0].toJSON().components;
  assert.deepEqual(buttons.map(b => b.url ?? b.custom_id), ['w:perks', 'https://www.instagram.com/atelier', 'https://www.tiktok.com/@art.test']);
  assert.doesNotMatch(JSON.stringify(p), /deleted/);
  g.levels.a = { level: 7, xp: 3 };
  const info = await click(custom(p));
  assert.match(info.embeds[0].data.description, /role2/);
  assert.equal(info.flags, 64);
  assert.match((await setup({ sub: 'rehber', kanal: chat, instagram: 'example.org/other' })).content, /kullanıcı adını/);
  assert.equal(sent.length, 1);
  g.settings.ticketRole = 'role1';
  await setup({ sub: 'rehber', kanal: chat });
  await setup();
  await setup({ sub: 'rehber', kanal: chat });
  assert.equal(sent.length, 2);
  assert.equal(custom(sent[1].payload, 1), 't:open');
  assert.doesNotMatch(JSON.stringify(sent[1].payload), /instagram|tiktok/i);
});
test('market: otomatik tamamlama, ücretsiz seçim, tek ödeme, takma', async () => {
  const i = interaction('a', { sub: 'al', focus: 'star ring' });
  await client.commands.get('market').autocomplete(i);
  assert.equal(i.result[0].value, 'star ring');
  const p = await run('market', interaction('a', { sub: 'al', urun: 'star ring' }));
  const select = interaction(); select.values = ['0'];
  assert.equal(custom(p), custom(await click('w:choose', select)));
  const acc = account(g, 'a');
  acc.balance = 2999;
  await click(custom(p));
  assert.equal(acc.balance, 2999);
  acc.balance = 9000;
  const stale = interaction(); stale.message.createdTimestamp -= 120001;
  await click(custom(p), stale);
  await click(custom(p), interaction('b'));
  assert.equal(acc.balance, 9000);
  const [purchase] = await Promise.all([click(custom(p)), click(custom(p))]);
  assert.deepEqual(album('a').owned, [0]);
  assert.equal(acc.balance, 6000);
  const equipped = [];
  guild.members.fetch = async () => ({ roles: { add: async r => equipped.push(r.id), cache: new Collection() } });
  await click(custom(purchase));
  assert.deepEqual(equipped, ['role0']);
  assert.match(money(10, g), /Wishlet/);
  assert.doesNotMatch(money(10, store.guild('other')), /Wishlet/);
});
test('rol hiyerarşisi, kanal izni ve rol yetkisi değiştiğinde ücret kesilmez', async () => {
  const acc = account(g, 'a'); acc.balance = 15000;
  const role = guild.roles.cache.get('role0');
  role.position = 101;
  await click('w:buy:a:0');
  role.position = 1; role.permissions.add(P.SendMessages);
  await click('w:roll:a:0-0');
  role.permissions.remove(P.SendMessages);
  chat.permissionOverwrites.cache.set(role.id, {});
  await click('w:buy:a:0');
  assert.equal(acc.balance, 15000);
  assert.deepEqual(album('a').owned, []);
});
test('dilek: oranlar, beşinci garanti, eski teklif ve albüm dolduğunda ücret yok', async () => {
  const a = album('a');
  assert.deepEqual(stars.odds(a).pools.map(p => p.weight), [72, 23, 5]);
  a.dry = 4;
  account(g, 'a').balance = 50000;
  const p = await run('makeawish');
  await Promise.all([click(custom(p)), click(custom(p))]);
  assert.equal(stars.stars[a.owned[0]].price, 10000);
  assert.equal(a.dry, 0);
  for (let n = 1; n < stars.stars.length; n++) await click(custom(await run('makeawish')));
  assert.equal(new Set(a.owned).size, 15);
  assert.equal(stars.odds(a).total, 0);
  assert.match((await run('makeawish')).content, /15\/15/);
  assert.equal(account(g, 'a').balance, 5000);
});
test('hediye: sadece alıcı kabul eder; çift tıklama ve yeniden oynatma sonuçsuz', async () => {
  album('a').spirits = [0];
  const yes = custom(await run('gift', interaction('a', { ruh: 0 })));
  await click(yes, interaction('c'));
  assert.deepEqual(album('a').spirits, [0]);
  await Promise.all([click(yes, interaction('b')), click(yes, interaction('b'))]);
  assert.deepEqual(album('b').spirits, [0]);
  assert.deepEqual(album('a').spirits, []);
  album('a').spirits = [0]; album('b').spirits = [];
  await click(yes, interaction('b'));
  assert.equal(album('a').gifts, 1);
  assert.deepEqual(album('b').spirits, []);
});
test('takas: yalnızca istenen ruhlar değişir, renk ve bakiye korunur', async () => {
  album('a').spirits = [0, 1]; album('b').spirits = [2]; album('a').owned = [0];
  const p = await run('trade', interaction('a', { ver: 0, al: 2 }));
  await click(custom(p), interaction('b'));
  assert.deepEqual(album('a').spirits, [2, 1]);
  assert.deepEqual(album('b').spirits, [0]);
  assert.deepEqual(album('a').owned, [0]);
  assert.deepEqual(g.economy, {});
  const saved = JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[guild.id];
  assert.deepEqual(saved.albums.b.spirits, [0]);
  assert.deepEqual(saved.wishOffers, {});
});
test('takas: tekliften sonra albüm değişirse iki tarafın da ruhu korunur', async () => {
  album('a').spirits = [0]; album('b').spirits = [1];
  const p = await run('trade', interaction('a', { ver: 0, al: 1 }));
  album('b').spirits.push(0);
  await click(custom(p), interaction('b'));
  assert.deepEqual(album('a').spirits, [0]);
  assert.deepEqual(album('b').spirits, [1, 0]);
});
test('davet: iptal, ret, iki dakika sınırı, bekleyen kabulün iptalle yarışması', async () => {
  const p = await run('hug');
  assert.match((await run('pat')).content, /Yeni daveti/);
  await Promise.all([click(custom(p), interaction('b')), click(custom(p, 2))]);
  assert.equal(g.wishOffers.a, undefined);
  album('a').socialUntil = 0;
  const q = await run('dream');
  await click(custom(q, 1), interaction('b'));
  assert.match((await click(custom(q), interaction('b'))).content, /sona erdi/);
  album('a').socialUntil = 0;
  const r = await run('stargaze');
  g.wishOffers.a.end = Date.now();
  assert.match((await click(custom(r), interaction('b'))).content, /sona erdi/);
});
test('adopt altı saat bekletir, aynı ruhu vermez', async () => {
  await run('adopt'); await run('adopt');
  assert.equal(album('a').spirits.length, 1);
  assert.ok(album('a').next > Date.now() + 21599000);
  album('a').next = 0;
  await run('adopt');
  assert.equal(new Set(album('a').spirits).size, 2);
});
test('tek yıldız bir kişiye, yağmur kişi başı bir kez ödeme yapar', async () => {
  g.starDrop = { id: 'msg', users: [], end: Date.now() + 60000, group: false };
  await Promise.all([click('w:catch'), click('w:catch', interaction('b'))]);
  assert.deepEqual(g.starDrop.users, ['a']);
  const before = account(g, 'a').balance;
  assert.ok(before >= 350 && before <= 600);
  g.starDrop = { ...g.starDrop, users: [], group: true };
  await Promise.all([click('w:catch'), click('w:catch'), click('w:catch', interaction('b'))]);
  assert.equal(account(g, 'a').balance, before + 150);
  assert.equal(account(g, 'b').balance, 250);
  g.starDrop.end = Date.now();
  await click('w:catch', interaction('c'));
  assert.equal(g.economy.c, undefined);
});
test('roll: yanlış kanal, çağrı sınırı, tek kişi, saatlik sınır ve zaman aşımı', async () => {
  const wrong = interaction(); wrong.channelId = 'market';
  await run('roll', wrong);
  assert.equal(g.spiritDrop, undefined);
  await run('roll');
  assert.match((await run('roll')).content, /Tekrar/);
  await Promise.all([click('w:claim'), click('w:claim', interaction('b'))]);
  assert.equal(g.spiritDrop.taken, 'a');
  assert.deepEqual(album('b').spirits, []);
  g.spiritDrop = { id: (g.spiritDrop.id + 1) % stars.stars.length, end: Date.now() + 10000, message: 'msg' };
  assert.match((await click('w:claim')).content, /yakalayabilirsin/);
  g.spiritDrop.end = Date.now();
  await click('w:claim', interaction('b'));
  assert.deepEqual(album('b').spirits, []);
});
test('sohbet etkinliği: karşılama bekleme süresi, bot ve tekrar filtresi, üç üyeli sohbet', async t => {
  t.mock.method(crypto, 'randomInt', () => 0);
  const send = (id, bot = false) => stars.onMessage({ guildId: guild.id, channelId: chat.id, channel: chat, content: 'merhaba', author: { id, bot } });
  g.noStarUntil = Date.now() + 120000;
  for (const id of 'abcdef') await send(id);
  g.noStarUntil = 0;
  for (const id of 'bbbbbb') await send(id);
  await send('bot', true);
  for (const id of 'acde') await send(id);
  assert.equal(g.starDrop, undefined);
  await send('f');
  assert.equal(g.starDrop.id, sent[1].id);
  assert.equal(g.starDrop.group, true);
  assert.equal(sent.length, 2);
});
test('eski market: iki eşzamanlı istekten biri işlenir, Discord hatasında ücret geri döner', async () => {
  g.shop.push({ roleId: 'role0', name: 'özel', price: 10 });
  const i = interaction('a', { sub: 'al', urun: 'özel' });
  let calls = 0;
  i.member.roles.add = async () => { calls++; throw new Error('rol eklenemedi'); };
  const results = await Promise.allSettled([run('market', i), run('market', i)]);
  assert.equal(results.filter(x => x.status === 'rejected').length, 1);
  assert.equal(calls, 1);
  assert.equal(account(g, 'a').balance, 100);
});
test('yeniden yüklenen süresi dolmuş kayıtlar temizlenir, bitmiş ödül mesajı ezilmez', async () => {
  const edits = [];
  chat.messages.edit = async (id, payload) => { assert.deepEqual(payload.components, []); edits.push(id); };
  await run('hug');
  g.wishOffers.a.end = 0;
  g.starDrop = { id: 'star', channel: chat.id, end: 0, users: ['b'], group: false };
  g.spiritDrop = { id: 0, channel: chat.id, message: 'spirit', end: 0 };
  store.flush();
  Object.assign(g, JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[guild.id]);
  await stars.tick(client);
  await stars.tick(client);
  assert.deepEqual(edits, ['msg', 'spirit']);
  assert.equal(g.spiritDrop, undefined);
  assert.equal(g.starDrop, undefined);
  assert.deepEqual(g.wishOffers, {});
});
test('karşılama otomatik rolü beklerken yıldızları durdurur, tek mesaj gönderir', async () => {
  const join = require('../src/events/members')[0];
  g.settings.welcomeChannel = market.id;
  g.settings.autoRole = 'role1';
  const member = { id: 'new', guild, displayAvatarURL: () => 'https://example.org/a.png',
    user: { bot: false, username: 'new', createdTimestamp: Date.now() - 1e10 },
    roles: { add: async () => { assert.ok(g.noStarUntil > Date.now() + 119000); } },
  };
  await join.execute(client, member);
  assert.equal(sent.length, 2);
  assert.deepEqual(sent[1].payload.allowedMentions.users, ['new']);
  assert.match(sent[1].payload.content, /adopt/);
});

const select = (id, values, uid = 'a') => click(id, Object.assign(interaction(uid), { values }));
const menuIds = p => p.components.flatMap(r => r.toJSON().components.map(c => c.custom_id));
function pair() {
  album('a').spirits = [0]; album('a').wants = [2];
  album('b').spirits = [2]; album('b').wants = [0];
}

test('koleksiyon özel açılır; arananlar, favori ve gizlilik kontrolleri', async () => {
  album('a').spirits = [0, 1];
  const p = await run('koleksiyon');
  assert.equal(p.flags, 64);
  assert.ok(menuIds(sent[0].payload).includes('c:home'));
  assert.ok(menuIds(await click('w:perks')).includes('c:home'));
  assert.ok(menuIds(await click('c:home')).includes('c:want:a'));
  await select('c:want:a', ['2','3','4']);
  for (const bad of [['0'], ['2','2'], ['2','3','4','5'], ['15'], [''], ['abc']]) await select('c:want:a', bad);
  await select('c:want:a', ['5'], 'b');
  assert.deepEqual(album('a').wants, [2, 3, 4]);
  await select('c:favorite:a', ['0']);
  await select('c:favorite:a', ['2']);
  assert.equal(album('a').favorite, 0);
  const profile = await run('profile', interaction('b', { user: 'a' }));
  assert.match(profile.embeds[0].data.description, /Favori ruh\*\* · star ring/);
  assert.match(profile.embeds[0].data.description, /Aradığı ruhlar\*\* · kissing a shooting star/);
  await click('c:clear:a'); await select('c:favorite:a', []);
  assert.equal(album('a').favorite, undefined);
  assert.deepEqual(album('a').wants, []);
  await setup({ sub: 'durdur' });
  assert.match((await click('c:home')).content, /açılmadı/);
});

test('keşif ve seviye ödülleri çift tıklama, yeniden yükleme ve seviye sıfırlamada tek seferlik', async () => {
  album('a').spirits = [0, 1, 2]; album('a').past = [1, 2];
  g.levels.a = { level: 20 };
  const p = await run('koleksiyon');
  assert.match(p.embeds[0].data.description, /3\/15 keşif/);
  assert.ok(menuIds(p).includes('c:collect:a'));
  await click('c:collect:a', interaction('b'));
  assert.equal(account(g, 'a').balance, 100);
  await Promise.all([click('c:collect:a'), click('c:collect:a')]);
  const saved = JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[guild.id];
  Object.assign(g, saved);
  assert.equal(account(g, 'a').balance, 1900);
  assert.equal(album('a').prizes.length, 3);
  g.levels.a.level = 0;
  await click('c:collect:a');
  g.levels.a.level = 45;
  g.settings.levelDisabled = true;
  await click('c:collect:a');
  assert.equal(account(g, 'a').balance, 1900);
  g.settings.levelDisabled = false;
  album('a').spirits = stars.stars.map((_, id) => id);
  const full = await click('c:collect:a');
  assert.equal(account(g, 'a').balance, 7200);
  assert.ok(!menuIds(full).includes('c:want:a'));
  assert.equal(album('a').prizes.length, 7);
});

test('eşleşme önce özel önizleme, sonra kanalda teklif ve alıcı onayı gerektirir', async () => {
  pair();
  const matches = await click('c:find:a');
  assert.equal(matches.flags, 64);
  const option = matches.components[0].toJSON().components[0].options[0];
  assert.equal(option.value, 'b:0:2');
  const preview = await select(custom(matches), [option.value]);
  assert.ok(!g.wishOffers);
  await click(custom(preview), interaction('c'));
  assert.ok(!g.wishOffers);
  const offer = await click(custom(preview));
  assert.deepEqual(album('a').spirits, [0]);
  assert.deepEqual(album('b').spirits, [2]);
  assert.equal(offer.flags, undefined);
  await click(custom(offer), interaction('b'));
  assert.deepEqual(album('a').spirits, [2]);
  assert.deepEqual(album('b').spirits, [0]);
  assert.deepEqual(album('a').wants, []);
  assert.deepEqual(album('b').wants, []);
  assert.deepEqual(album('a').past, [0]);
  assert.match((await run('koleksiyon')).embeds[0].data.description, /2\/15 keşif/);
});

test('eşleşme: favoriler, görünmeyen kanal, silinen istek ve ayrılan üye geçersizdir', async () => {
  pair();
  album('b').favorite = 2;
  assert.match((await click('c:find:a')).content, /eşleşme yok/);
  delete album('b').favorite;
  const permissions = chat.permissionsFor;
  chat.permissionsFor = () => new PermissionsBitField(0n);
  assert.match((await click('c:find:a')).content, /eşleşme yok/);
  chat.permissionsFor = permissions;
  const preview = await select('c:preview:a', ['b:0:2']);
  const old = guild.members.cache.get('b');
  guild.members.cache.delete('b');
  assert.match((await click(custom(preview))).content, /geçerli değil/);
  guild.members.cache.set('b', old);
  const offer = await click(custom(preview));
  await click('c:clear:b', interaction('b'));
  await click(custom(offer), interaction('b'));
  assert.deepEqual(album('a').spirits, [0]);
  assert.deepEqual(album('b').spirits, [2]);
});

test('hediye sonrası eski favori kalkar, keşif kalır ve alıcının listesi güncellenir', async () => {
  pair(); album('a').favorite = 0;
  const offer = await run('gift', interaction('a', { ruh: 0 }));
  await click(custom(offer), interaction('b'));
  assert.equal(album('a').favorite, undefined);
  assert.deepEqual(album('b').wants, []);
  assert.deepEqual(album('a').past, [0]);
  assert.match((await run('koleksiyon')).embeds[0].data.description, /1\/15 keşif/);
});

test('adopt ve roll arananı listeden kaldırır, yeniden keşif ikinci kez sayılmaz', async t => {
  t.mock.method(crypto, 'randomInt', () => 0);
  album('a').past = [0]; album('a').wants = [0, 1];
  await run('adopt');
  assert.deepEqual(album('a').wants, [1]);
  g.spiritDrop = { id: 1, end: Date.now() + 10000, message: 'msg' };
  await click('w:claim');
  assert.deepEqual(album('a').wants, []);
  assert.match((await run('koleksiyon')).embeds[0].data.description, /2\/15 keşif/);
  assert.match((await click('c:collect:a')).content, /alınabilecek ödül yok/);
});

test('15 rolün yazımı ve menü sırası korunur; seçimler kalıcı albüm kimliklerine gider', async () => {
  const names = ['sleepy star', 'angel tears', 'shh..', 'pink glaxy', 'star ring', 'ice blue galaxy', 'starry beach',
    'kissing a shooting star', 'aurora', 'star florist', 'catching a cloud', 'silent wish', 'void tears', 'dreamless', 'halley voids'];
  const options = sent[0].payload.components[0].toJSON().components[0].options;
  assert.deepEqual(options.map(o => o.label), names);
  assert.equal(new Set(options.map(o => o.value)).size, names.length);
  const offered = client.commands.get('trade').data.toJSON().options.find(o => o.name === 'ver').choices;
  assert.deepEqual(offered.map(o => o.name), names);
  for (const { label, value } of options) {
    assert.equal(guild.roles.cache.get(g.settings.sush.roles[value]).name, label);
    assert.equal(stars.stars[value].name, label);
  }
  assert.deepEqual((await select('w:choose', ['14'])).components[0].toJSON().components[0].custom_id, 'w:buy:a:14');
});

test('12 eski rolü yerinde günceller, üç rol ekler, albümü ve bakiyeyi değiştirmez', async () => {
  const ids = g.settings.sush.roles;
  for (let n = 12; n < 15; n++) { guild.roles.cache.delete(ids[n]); delete ids[n]; }
  for (let n = 0; n < 12; n++) guild.roles.cache.get(ids[n]).name = stars.stars[n].legacyName;
  const original = { ...ids };
  album('a').spirits = [3, 6, 11]; album('a').owned = [0, 4];
  account(g, 'a').balance = 1295;
  const before = JSON.stringify([g.albums, g.economy]);
  const changed = guild.roles.cache.get(ids[11]);
  changed.mentionable = true;
  assert.match(await setup(), /kontrol/);
  assert.equal(guild.roles.cache.get(ids[0]).name, '✦ Yörünge');
  assert.equal(guild.roles.cache.size, 12);
  changed.mentionable = false;
  await setup(); await setup();
  for (const [n, id] of Object.entries(original)) {
    assert.equal(ids[n], id);
    assert.equal(guild.roles.cache.get(id).name, stars.stars[n].name);
  }
  assert.equal(guild.roles.cache.size, 15);
  assert.equal(sent.length, 1);
  assert.equal(JSON.stringify([g.albums, g.economy]), before);
});
