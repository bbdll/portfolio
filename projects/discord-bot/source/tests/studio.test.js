const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { ChannelType, Collection, PermissionsBitField, PermissionFlagsBits: P } = require('discord.js');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sush-studio-'));
const guildId = process.env.GUILD_ID = '100000000000000001';
process.env.BOT_DB_FILE = path.join(dir, 'db.json');
const store = require('../src/utils/store');
const studio = require('../src/features/studio');
const raw = require('../src/events/studio');
const { loadCommands, loadFeatures } = require('../src/handler');
const client = { features: new Collection(), commands: loadCommands(new Collection()) };
loadFeatures(client);
const g = store.guild(guildId);
const room = '100000000000000002';
const link = id => `https://discord.com/channels/${guildId}/${room}/${id}`;
const day = 86400000;
const monday = Date.parse('2026-12-14T09:00:00+03:00');
const perms = new PermissionsBitField([P.ViewChannel, P.ReadMessageHistory]);
let now, channel, messages, panels;
let serial = 200000000000000000n;
const next = () => String(++serial);
const controls = payload => payload.components.flatMap(r => r.toJSON().components);
const key = (p, label) => controls(p).find(b => b.label === label).custom_id;
const body = p => p.embeds[0].data.description;
function check(p) {
  if (!p?.embeds) return p;
  for (const embed of p.embeds) embed.toJSON();
  const ids = controls(p).map(b => b.custom_id).filter(Boolean);
  assert.equal(ids.length, new Set(ids).size);
  assert.ok(ids.every(id => id.length <= 100));
  assert.deepEqual(p.allowedMentions, { parse: [] });
  return p;
}
function user(uid = 'a', sub = 'konu', opts = {}) {
  return {
    id: next(), guildId, channelId: room, channel, user: { id: uid }, memberPermissions: perms,
    guild: { ownerId: 'a', members: { me: { id: 'bot' } } }, appPermissions: new PermissionsBitField(P.Administrator),
    options: { getSubcommand: () => sub, getString: k => opts[k], getBoolean: k => opts[k] },
    reply: check, update: check, editReply: check, deferReply: async p => assert.equal(p.flags, 64),
  };
}
const run = i => client.commands.get('atolye').execute(i);
const click = (id, i = user()) => client.features.get('d').button(i, id.split(':').slice(1));
const send = (id, uid = 'a', on = false) => run(user(uid, 'ekle', { mesaj: link(id), geribildirim: on }));
function drawing(uid = 'a', extra = {}) {
  const id = next();
  messages.set(id, { id, author: { id: uid }, channelId: room, createdTimestamp: now,
    attachments: new Collection([['img', { contentType: 'image/png', spoiler: false, url: 'https://example.org/secret.png' }]]), ...extra });
  return id;
}
function event(t, data) { raw.execute(null, { t, d: { guild_id: guildId, channel_id: room, ...data } }); }
test.beforeEach(async t => {
  now = monday;
  t.mock.method(Date, 'now', () => now);
  for (const k of Object.keys(g)) delete g[k];
  store.guild(guildId);
  g.settings.sush = { active: true, channels: {} };
  messages = new Map(); panels = [];
  channel = { type: ChannelType.GuildText, messages: { fetch: async ref => messages.get(ref.message ?? ref) },
    async send(payload) {
      const m = { id: next(), author: { id: 'bot' }, payload: check(payload), async edit(p) { this.payload = check(p); return this; } };
      messages.set(m.id, m); panels.push(m); return m;
    },
  };
  assert.match(await run(user('a','pano')), /açıldı/);
});
test.after(() => { store.flush(); fs.rmSync(dir, { recursive: true, force: true }); });

test('pano yalnızca hedef sahibi tarafından tek kanalda güncellenir', async () => {
  assert.match((await run(user('b', 'pano'))).content, /sahibi/);
  assert.match((await run({ ...user('a', 'pano'), channelId: 'else' })).content, /başka/);
  assert.match((await run({ ...user('a', 'pano'), appPermissions: perms })).content, /embed/);
  await Promise.all([run(user('a', 'pano')), run(user('a', 'pano'))]);
  assert.equal(panels.length, 1);
  assert.equal(g.settings.sush.studioPanel, panels[0].id);
  panels[0].author.id = 'stranger';
  assert.match(await run(user('a', 'pano')), /ait değil/);
});
test('konu herkes için aynı, UTC+3 gece yarısında değişir; başka kanalda kayıt gizli', async () => {
  now = Date.parse('2026-12-15T20:59:59Z');
  const a = await run(user());
  assert.equal(a.flags, 64);
  assert.equal(a.embeds[0].data.title, (await click('d:konu', user('b'))).embeds[0].data.title);
  now += 1000;
  assert.notEqual(a.embeds[0].data.title, (await run(user())).embeds[0].data.title);
  assert.equal((await run({ ...user(), channelId: 'other' })).components.length, 0);
  assert.match((await click('d:sergi', { ...user(), channelId: 'other' })).content, /erişimin/);
  assert.match((await run({ ...user('a','defter'), memberPermissions: new PermissionsBitField(0n) })).content, /erişim/);
});
test('yalnızca bu kanaldaki güncel, görünür ve kullanıcıya ait dosya kabul edilir', async () => {
  const id = drawing();
  for (const mesaj of [link(id).replace(guildId,'123'), link(id).replace(room,'456'), link(id).replace('discord.com','discord.com.example.org')]) {
    assert.match((await run(user('a','ekle',{ mesaj }))).content, /bağlantı/);
  }
  assert.match(await send(drawing('b')), /sana ait/);
  assert.match(await send(drawing('a', { webhookId: 'hook' })), /sana ait/);
  assert.match(await send(drawing('a', { createdTimestamp: now - day })), /bugün/);
  for (const file of [{ contentType: 'text/plain' }, { contentType: 'image/webp', spoiler: true }]) {
    assert.match(await send(drawing('a', { attachments: new Collection([['1', file]]) })), /dosyası/);
  }
  assert.equal(g.studio, undefined);
});
test('eşzamanlı ekleme bir kayıt açar; dosya ve mesaj içeriği kaydedilmez', async () => {
  const id = drawing();
  const reply = await Promise.all([send(id), send(drawing())]);
  assert.equal(reply.filter(r => r.embeds).length, 1);
  assert.deepEqual(Object.keys(g.studio), [id]);
  assert.doesNotMatch(JSON.stringify(g.studio), /example.org|secret.png/);
  assert.equal(controls(reply[0])[0].url, link(id));
  assert.equal(g.studio[id].votes, null);
});
test('geri bildirim izinli, tek seçimli ve geri alınabilir; sonuçlar yalnızca sanatçıya görünür', async () => {
  const id = drawing();
  const mine = await send(id);
  const open = key(mine, 'Geri bildirimi aç');
  await click(open, user('b'));
  assert.equal(g.studio[id].votes, null);
  const settings = await click(open);
  const page = await click('d:sergi', user('b'));
  await click(key(page, 'Renkler'), user('a'));
  assert.deepEqual(g.studio[id].votes, {});
  await click(key(page, 'Renkler'), user('b'));
  const voted = await click(key(page, 'Işık'), user('b'));
  assert.deepEqual(g.studio[id].votes, { b: 1 });
  assert.doesNotMatch(body(voted), /Işık: 1/);
  assert.match(body(await click('d:defter')), /Işık: 1/);
  await click(key(page, 'Işık'), user('b'));
  assert.deepEqual(g.studio[id].votes, {});
  await click(key(page, 'Çizgiler'), user('b'));
  await click(key(settings, 'Geri bildirimi kapat'));
  assert.match((await click(key(page, 'Renkler'), user('b'))).content, /veremezsin/);
  assert.equal(g.studio[id].votes, null);
});
test('sergi sayfalama, defter ayrımı, moderasyon ve eski düğmeler', async () => {
  const id = drawing(); await send(id);
  await send(drawing('b'), 'b');
  const gallery = await click('d:sergi', user('c'));
  const nextPage = await click(key(gallery,'Sonraki'), user('c'));
  assert.equal(controls(nextPage)[0].url, link(id));
  assert.doesNotMatch(body(await click('d:defter', user('b'))), /<@a>/);
  const remove = key(await click('d:sergi', user('b')), 'Sergiden kaldır');
  assert.match((await click(remove, user('c'))).content, /yetkin/);
  await click(remove, { ...user('c'), memberPermissions: new PermissionsBitField(P.Administrator) });
  assert.deepEqual(Object.keys(g.studio), [id]);
  const old = key(await click('d:defter'), 'Sergiden kaldır');
  await click(old); await send(id);
  assert.match((await click(old)).content, /artık/);
  assert.ok(messages.has(id) && g.studio[id]);
});
test('üç ayrı gün 300 Wishlet, yeniden başlatma ve yeniden eklemede tek ödeme, yeni haftada yeni ödül', async () => {
  for (let n = 0; n < 3; n++) { now = monday + n * day; await send(drawing()); }
  assert.equal(g.economy.a.balance, 400);
  Object.assign(g, JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds[guildId]);
  await click(key(await click('d:defter'), 'Sergiden kaldır'));
  await send(drawing());
  assert.equal(g.economy.a.balance, 400);
  for (let n = 7; n < 10; n++) { now = monday + n * day; await send(drawing()); }
  assert.equal(g.economy.a.balance, 700);
  assert.equal(Object.keys(g.studio).length, 3);
  now += 7 * day;
  studio.prune(g);
  assert.deepEqual(g.studio, {});
  assert.equal(g.studioBonus, undefined);
});
test('kaynak mesaj silme, dosya kaldırma ve kanal silme sergiyi temizler', async () => {
  const id = drawing(); await send(id);
  event('MESSAGE_UPDATE', { id, content: 'düzeltme' });
  event('MESSAGE_DELETE', { id, channel_id: 'other' });
  assert.ok(g.studio[id]);
  event('MESSAGE_UPDATE', { id, attachments: [] });
  assert.ok(!g.studio[id]);
  await send(id); event('MESSAGE_DELETE_BULK', { ids: [id] });
  assert.ok(!g.studio[id]);
  await send(id); event('MESSAGE_DELETE', { id });
  assert.ok(!g.studio[id]);
  await send(id); event('CHANNEL_DELETE', { id: room });
  assert.equal(g.studio, undefined);
  assert.equal(g.settings.sush.channels.studio, undefined);
});
test('durdurma Discord yanıtını bekleyen kaydı ve eski pano butonlarını engeller', async () => {
  const pending = send(drawing());
  g.settings.sush.active = false;
  assert.match(await pending, /kapalı/);
  assert.equal(g.studio, undefined);
  assert.match((await click('d:sergi')).content, /kapalı/);
  assert.match((await run(user())).content, /kapalı/);
});
