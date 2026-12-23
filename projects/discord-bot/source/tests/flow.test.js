/**
 * 5v5 akışını sahte Discord nesneleriyle baştan sona çalıştırır:
 * lobi -> katılım -> kaptan draftı -> harita ban/pick -> maç -> sonuç -> ELO -> temizlik.
 * discord.js'in embed/buton/menü doğrulamaları gerçek olduğu için geçersiz bir bileşen burada patlar.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { Collection } = require('discord.js');

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-test-${process.pid}-${Date.now()}.json`);

const store = require('../src/utils/store');
const match = require('../src/features/match');

const GUILD_ID = 'g1';
const CHANNEL_ID = 'text1';
const messages = new Map();
const created = [];

function makeMember(id) {
  const member = {
    id,
    displayName: `Oyuncu${id}`,
    voice: { channelId: null, setChannel: async () => {} },
    roles: {
      cache: new Collection(),
      add: async (id) => void (Array.isArray(id) ? id : [id]).forEach((r) => member.roles.cache.set(r, r)),
      remove: async (id) => void (Array.isArray(id) ? id : [id]).forEach((r) => member.roles.cache.delete(r)),
    },
  };
  return member;
}

function unused() {
  return {
    id: 'x',
    displayName: 'x',
    voice: {},
    roles: { cache: new Map() },
  };
}

const members = new Collection();
for (let i = 1; i <= 10; i++) members.set(`u${i}`, makeMember(`u${i}`));

const channelSends = [];
const textChannel = {
  id: CHANNEL_ID,
  parentId: 'cat1',
  messages: { fetch: async (id) => messages.get(id) },
  send: async (p) => (channelSends.push(p), {}),
};

const guild = {
  id: GUILD_ID,
  roles: { everyone: { id: GUILD_ID }, cache: new Collection(['r1', 'r2', 'r3', 'r4', 'r5', 'r6', 'r7', 'r8', 'r9'].map((id) => [id, { id }])) },
  members: { me: { id: 'bot' }, cache: members, fetch: async () => {} },
  channels: {
    cache: new Map([[CHANNEL_ID, textChannel]]),
    create: async (data) => {
      const ch = { id: `voice${created.length + 1}`, name: data.name, members: new Map(), delete: async () => guild.channels.cache.delete(ch.id), data };
      created.push(ch);
      guild.channels.cache.set(ch.id, ch);
      return ch;
    },
  },
};

function newMessage(id) {
  const message = { id, payloads: [], edit: async (p) => message.payloads.push(p) };
  messages.set(id, message);
  return message;
}

function interactionFor(userId, message, extra = {}) {
  const member = members.get(userId);
  const i = {
    guild,
    guildId: GUILD_ID,
    channelId: CHANNEL_ID,
    user: { id: userId },
    member,
    memberPermissions: { has: () => false },
    message,
    replied: false,
    deferred: false,
    log: [],
    reply: async (p) => (i.log.push(['reply', p]), (i.replied = true)),
    update: async (p) => i.log.push(['update', p]),
    deferUpdate: async () => (i.deferred = true),
    editReply: async (p) => {
      i.log.push(['editReply', p]);
      message.payloads.push(p);
    },
    followUp: async (p) => i.log.push(['followUp', p]),
    fetchReply: async () => message,
    ...extra,
  };
  return i;
}

const lastPayload = (message) => message.payloads.at(-1);
const g = () => store.guild(GUILD_ID);
const stateOf = (messageId) => g().matches[messageId];

async function openLobby(host, opts) {
  const message = newMessage(`msg-${Math.random().toString(36).slice(2)}`);
  const i = interactionFor(host, message);
  i.reply = async (p) => message.payloads.push(p);
  await match.createLobby(i, opts);
  return message;
}

test('lobi oluşturulur ve doğru bileşenleri render eder', async () => {
  const message = await openLobby('u1', { game: 'valorant', mode: 'captain', size: 2, mapMode: 'veto', useRoles: false });
  const payload = lastPayload(message);
  assert.equal(payload.embeds[0].data.title, 'Valorant 2v2 lobby');
  assert.match(payload.embeds[0].data.footer.text, /1\/4/, 'altbilgi doluluğu göstermeli');
  assert.equal(payload.embeds[0].data.author, undefined, 'başlık varken üst etiket olmamalı');
  assert.equal(payload.components[0].components.length, 4);
  assert.equal(stateOf(message.id).status, 'lobby');
});

test('Valorant kaptan modu: katılım -> draft -> harita ban -> maç -> sonuç -> ELO -> temizlik', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const message = await openLobby('u1', { game: 'valorant', mode: 'captain', size: 2, mapMode: 'veto', useRoles: false });
  const m = stateOf(message.id);

  for (const uid of ['u2', 'u3', 'u4']) await match.button(interactionFor(uid, message), ['join']);
  assert.equal(m.status, 'draft', 'lobi dolunca draft başlamalı');
  assert.equal(m.captains.length, 2);

  // Aynı oyuncu ikinci kez katılamaz / lobi doluyken katılım reddedilir
  const late = interactionFor('u5', message);
  await match.button(late, ['join']);
  assert.match(JSON.stringify(late.log[0][1]), /lobi kapanmış/);

  // Draft: sıradaki kaptan son kalan oyuncuyu seçer, geri kalan otomatik atanır
  const captain = m.captains[m.order[m.turn] === 'A' ? 0 : 1];
  const pickable = m.pool[0];
  const wrong = interactionFor(m.players.find((p) => !m.captains.includes(p)), message, { values: [pickable] });
  await match.select(wrong, ['pick']);
  assert.match(JSON.stringify(wrong.log[0][1]), /Sıra sende değil/);
  await match.select(interactionFor(captain, message, { values: [pickable] }), ['pick']);

  assert.equal(m.status, 'veto', 'takımlar tamamlanınca harita ban/pick başlamalı');
  assert.equal(m.teams.A.length + m.teams.B.length, 4);
  assert.equal(new Set([...m.teams.A, ...m.teams.B]).size, 4);

  // Harita ban: 7 harita -> 6 ban, sonda tek harita kalır
  let guard = 0;
  while (m.status === 'veto' && guard++ < 10) {
    const turnCaptain = m.vetoCaptains[m.banned.length % 2 === 0 ? 0 : 1];
    await match.select(interactionFor(turnCaptain, message, { values: [m.maps[0]] }), ['ban']);
  }
  assert.equal(m.status, 'playing');
  assert.ok(m.map, 'harita seçilmiş olmalı');
  const startMsg = channelSends.findLast((p) => p.files?.length);
  assert.equal(startMsg.files[0].name, 'mac-basladi.png', 'maç başlayınca takım kartı gönderilmeli');
  assert.match(startMsg.content, /başladı/);
  assert.ok(['A', 'B'].includes(m.attackers));
  assert.equal(m.voice.A && m.voice.B ? true : false, true, 'iki ses kanalı açılmalı');
  assert.equal(created.length >= 2, true);
  const playing = lastPayload(message).embeds[0].data;
  assert.match(playing.description, new RegExp(m.map));

  // Sonuç: yetkisiz kişi giremez, host girer, onay ister
  const outsider = interactionFor(m.players.find((p) => p !== m.hostId && !m.captains.includes(p)), message);
  await match.button(outsider, ['win', 'A']);
  assert.match(JSON.stringify(outsider.log[0][1]), /sadece host/);

  const winner = 'A';
  const loser = 'B';
  const before = Object.fromEntries(m.players.map((p) => [p, match.getPlayer(g(), p, 'valorant').elo]));
  await match.button(interactionFor(m.hostId, message), ['win', winner]);
  const confirm = interactionFor(m.hostId, newMessage('ephemeral'));
  await match.button(confirm, ['final', winner, message.id]);

  assert.equal(m.status, 'finished');
  for (const p of m.teams[winner]) assert.ok(match.getPlayer(g(), p, 'valorant').elo > before[p], 'kazananın ELO değeri artmalı');
  for (const p of m.teams[loser]) assert.ok(match.getPlayer(g(), p, 'valorant').elo < before[p], 'kaybedenin ELO değeri azalmalı');
  assert.equal(match.getPlayer(g(), m.teams[winner][0], 'lol').wins, 0, 'LoL istatistiği Valorant maçından etkilenmemeli');
  assert.match(JSON.stringify(lastPayload(message).embeds[0].data), /Team A won/);
  const resultMsg = channelSends.findLast((p) => p.files?.length);
  assert.equal(resultMsg.files[0].name, 'mac-sonucu.png', 'maç bitince sonuç kartı gönderilmeli');
  assert.equal(resultMsg.components[0].components[0].toJSON().custom_id.startsWith('m:again:'), true);

  // Onay iki kez basılırsa ELO ikinci kez uygulanmaz
  const afterFirst = match.getPlayer(g(), m.teams[winner][0], 'valorant').elo;
  await match.button(interactionFor(m.hostId, newMessage('e2')), ['final', winner, message.id]);
  assert.equal(match.getPlayer(g(), m.teams[winner][0], 'valorant').elo, afterFirst);

  // Temizlik: süre dolunca ses kanalları silinir ve maç kaydı kalkar
  m.cleanupAt = Date.now() - 1;
  await match.sweep({ guilds: { cache: new Map([[GUILD_ID, guild]]) } });
  assert.equal(stateOf(message.id), undefined);
  assert.equal(created.filter((c) => guild.channels.cache.has(c.id)).length, 0, 'ses kanalları silinmeli');
});

test('LoL ELO dengeli mod + rol dağıtımı 5v5', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const message = await openLobby('u1', { game: 'lol', mode: 'elo', size: 5, mapMode: 'none', useRoles: true });
  const m = stateOf(message.id);
  for (let i = 2; i <= 10; i++) await match.button(interactionFor(`u${i}`, message), ['join']);

  assert.equal(m.status, 'playing');
  assert.equal(m.teams.A.length, 5);
  assert.equal(m.teams.B.length, 5);
  for (const team of ['A', 'B']) assert.equal(new Set(m.teams[team].map((id) => m.assign[id])).size, 5, 'her takımda 5 farklı pozisyon');
  const text = JSON.stringify(lastPayload(message).embeds[0].data);
  assert.match(text, /Mid|Top|Jungle|ADC|Support/);
  assert.doesNotMatch(text, /\*\*Map\*\*/, 'LoL maçında harita satırı olmamalı');

  // Başka bir lobiye oyuncu aynı anda iki maçta olamaz
  const second = await openLobby('u2', { game: 'lol', mode: 'random', size: 5, mapMode: 'none', useRoles: false }).catch(() => null);
  assert.equal(Object.values(g().matches).filter((x) => x.players.includes('u2') && x.status !== 'finished').length, 1);
  void second;
});

test('lobi iptal ve host devri', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const message = await openLobby('u1', { game: 'genel', mode: 'random', size: 5, mapMode: 'none', useRoles: false });
  const m = stateOf(message.id);
  await match.button(interactionFor('u2', message), ['join']);
  await match.button(interactionFor('u1', message), ['leave']);
  assert.equal(m.hostId, 'u2', 'host ayrılınca sıradaki oyuncuya geçmeli');

  const stranger = interactionFor('u7', message);
  await match.button(stranger, ['cancel']);
  assert.match(JSON.stringify(stranger.log[0][1]), /Sadece host/);

  await match.button(interactionFor('u2', message), ['cancel']);
  assert.equal(stateOf(message.id), undefined);
  assert.match(JSON.stringify(lastPayload(message).embeds[0].data), /Cancelled/);
});

test('Genel 1v1 ve 2v2 küçük lobiler çalışır', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const message = await openLobby('u1', { game: 'genel', mode: 'captain', size: 1, mapMode: 'none', useRoles: false });
  await match.button(interactionFor('u2', message), ['join']);
  const m = stateOf(message.id);
  assert.equal(m.status, 'playing', '1v1 kaptan modunda havuz boş, direkt başlamalı');
  assert.deepEqual([m.teams.A.length, m.teams.B.length], [1, 1]);
});

test('hızlı lobi paneli, oyuncu atma, rank rolü, geçmiş ve "aynı ayarlarla yeni lobi"', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  g().history.length = 0;
  g().settings.rankRoles = { valorant: { Iron: 'r1', Bronze: 'r2', Silver: 'r3', Gold: 'r4', Platinum: 'r5', Diamond: 'r6', Ascendant: 'r7', Immortal: 'r8', Radiant: 'r9' } };

  // Panel butonu: varsayılan ayarlarla Valorant lobisi
  const panel = newMessage('panel-msg');
  await match.button(interactionFor('u1', panel), ['new', 'valorant']);
  const m = stateOf('panel-msg');
  assert.equal(m.game, 'valorant');
  assert.equal(m.mode, 'elo');
  assert.equal(m.size, 5);
  assert.equal(m.mapMode, 'veto');
  assert.equal(match.button(interactionFor('u1', panel), ['new', 'yok']) instanceof Promise, true);

  // Host oyuncu atar, yetkisiz kişi atamaz
  await match.button(interactionFor('u2', panel), ['join']);
  await match.button(interactionFor('u3', panel), ['join']);
  const stranger = interactionFor('u3', panel);
  await match.button(stranger, ['kickmenu']);
  assert.match(JSON.stringify(stranger.log[0][1]), /host ve yetkililerin işi/);

  const menu = interactionFor('u1', panel);
  await match.button(menu, ['kickmenu']);
  const options = menu.log[0][1].components[0].components[0].toJSON().options.map((o) => o.value);
  assert.deepEqual(options, ['u2', 'u3'], 'host listede olmamalı');
  const pick = interactionFor('u1', panel, { values: ['u2'] });
  await match.select(pick, ['kick', 'panel-msg']);
  assert.deepEqual(m.players, ['u1', 'u3']);
  assert.match(JSON.stringify(pick.log[0][1]), /çıkarıldı/);

  // Maçı bitir: 1v1 Genel yerine aynı lobiyi doldur
  for (const uid of ['u4', 'u5', 'u6', 'u7', 'u8', 'u9', 'u10', 'u2']) await match.button(interactionFor(uid, panel), ['join']);
  assert.equal(m.status, 'veto');
  let guard = 0;
  while (m.status === 'veto' && guard++ < 10) {
    const captain = m.vetoCaptains[m.banned.length % 2 === 0 ? 0 : 1];
    await match.select(interactionFor(captain, panel, { values: [m.maps[0]] }), ['ban']);
  }
  assert.equal(m.status, 'playing');
  await match.button(interactionFor(m.hostId, panel), ['win', 'A']);
  await match.button(interactionFor(m.hostId, newMessage('eph')), ['final', 'A', panel.id]);

  // Geçmiş
  assert.equal(g().history.length, 1);
  const entry = g().history[0];
  assert.equal(entry.game, 'valorant');
  assert.equal(entry.winner, 'A');
  assert.equal(entry.changes.length, 10);
  assert.ok(entry.map);

  // Rank rolü: herkes yeni ELO'sunun kademesine göre tek rank rolü taşır
  // (kazanan 1016 ve kaybeden 984, Valorant merdivenine göre ikisi de Silver)
  const roleOfTier = g().settings.rankRoles.valorant;
  for (const c of entry.changes) {
    const roles = [...members.get(c.id).roles.cache.keys()];
    assert.deepEqual(roles, [roleOfTier[match.tierOf(c.elo, 'valorant').name]], `${c.id} yalnızca kendi kademesinin rolünü almalı`);
    assert.deepEqual(roles, ['r3'], 'Valorant 984-1016 ELO Silver rolü olmalı');
  }

  // Kademe sınırı: ELO yükselince rol değişir ve eskisi kalkar
  const player = members.get('u1');
  await match.syncRankRole(guild, g(), 'valorant', 'u1', 1380);
  assert.deepEqual([...player.roles.cache.keys()], ['r6'], 'Valorant 1380 = Diamond');
  await match.syncRankRole(guild, g(), 'valorant', 'u1', 400);
  assert.deepEqual([...player.roles.cache.keys()], ['r1'], 'Valorant 400 = Iron');
  assert.equal(match.tierOf(1000).name, 'Gold', 'genel merdiven: 1000 = Gold');
  assert.equal(match.tierOf(1450).name, 'Legend');
  assert.equal(match.tierOf(0).name, 'Bronze');

  // Eski sunucular: Türkçe adlarla (Bronz, Gümüş, Altın...) oluşturulmuş genel rank rolü eşlemesi çalışmaya devam eder
  g().settings.rankRoles.genel = { Bronz: 'r1', 'Gümüş': 'r2', Altın: 'r3', Platin: 'r4', Elmas: 'r5', Efsane: 'r6' };
  await match.syncRankRole(guild, g(), 'genel', 'u1', 1500);
  assert.deepEqual([...player.roles.cache.keys()], ['r6'], 'eski Türkçe eşleme Legend (Efsane) rolünü vermeli');

  // "Aynı ayarlarla yeni lobi"
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const again = newMessage('again-msg');
  await match.button(interactionFor('u4', again), ['again', String(entry.number)]);
  const next = stateOf('again-msg');
  assert.equal(next.hostId, 'u4');
  assert.equal(next.game, 'valorant');
  assert.equal(next.mode, 'elo');
  const missing = interactionFor('u4', newMessage('x'));
  await match.button(missing, ['again', '99999']);
  assert.match(JSON.stringify(missing.log[0][1]), /kaydı artık bulunmuyor/);
});

test('aynı anda çok fazla lobi açılamaz', async () => {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  const config = require('../src/config');
  for (let i = 0; i < config.match.maxActiveMatches; i++) {
    g().matches[`dolgu-${i}`] = { status: 'lobby', players: [`x${i}`], createdAt: Date.now() };
  }
  const i = interactionFor('u1', newMessage('fazla'));
  await match.createLobby(i, { game: 'lol', mode: 'random', size: 5, mapMode: 'none', useRoles: false });
  assert.match(JSON.stringify(i.log[0][1]), /en fazla/);
  for (const id of Object.keys(g().matches)) delete g().matches[id];
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
});
