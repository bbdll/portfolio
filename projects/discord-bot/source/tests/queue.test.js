/**
 * LoL sırası (/register): pozisyon tercihine göre takım kurma, sıraya girme/çıkma, 10 kişide otomatik başlama,
 * eşzamanlı kayıtlarda tek sıra ve /register komutunun seçici davranışı. Sahte Discord nesneleriyle çalışır.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { Collection } = require('discord.js');

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-queue-test-${process.pid}-${Date.now()}.json`);

const store = require('../src/utils/store');
const match = require('../src/features/match');
const register = require('../src/commands/register');

const GUILD_ID = 'gq';
const LOBBY = 'lobby-text';
const ROLES = match.GAMES.lol.roles;

function makeMember(id) {
  return {
    id,
    displayName: `Oyuncu${id}`,
    displayAvatarURL: () => null,
    voice: { channelId: null, setChannel: async () => {} },
    roles: { cache: new Collection(), add: async () => {}, remove: async () => {} },
  };
}

const members = new Collection();
for (let i = 1; i <= 14; i++) members.set(`p${i}`, makeMember(`p${i}`));

const messages = new Map();
let messageCounter = 0;
const sent = [];
const lobbyChannel = {
  id: LOBBY,
  parentId: 'cat',
  send: async (payload) => {
    sent.push(payload);
    const message = { id: `qm${++messageCounter}`, payloads: [payload] };
    message.edit = async (p) => message.payloads.push(p);
    messages.set(message.id, message);
    return message;
  },
  messages: { fetch: async (id) => messages.get(id) },
};

const guild = {
  id: GUILD_ID,
  roles: { everyone: { id: GUILD_ID }, cache: new Collection() },
  members: { me: { id: 'bot' }, cache: members, fetch: async () => {} },
  channels: {
    cache: new Map([[LOBBY, lobbyChannel]]),
    create: async (data) => {
      const ch = { id: `v${Math.random().toString(36).slice(2)}`, name: data.name, members: new Map(), delete: async () => {} };
      guild.channels.cache.set(ch.id, ch);
      return ch;
    },
  },
};

const g = () => store.guild(GUILD_ID);
g().settings.matchChannel = LOBBY;

function interactionFor(userId, extra = {}) {
  const i = {
    guild,
    guildId: GUILD_ID,
    channelId: LOBBY,
    channel: lobbyChannel,
    user: { id: userId, username: userId },
    member: members.get(userId),
    memberPermissions: { has: () => false },
    log: [],
    replied: false,
    deferred: false,
    reply: async (p) => (i.log.push(['reply', p]), (i.replied = true)),
    deferReply: async () => (i.deferred = true),
    deferUpdate: async () => (i.deferred = true),
    editReply: async (p) => i.log.push(['editReply', p]),
    followUp: async (p) => i.log.push(['followUp', p]),
    update: async (p) => i.log.push(['update', p]),
    ...extra,
  };
  return i;
}

const desc = (embed) => embed.toJSON().description;
const queue = () => match.findQueue(g());

function reset() {
  for (const id of Object.keys(g().matches)) delete g().matches[id];
  g().lolProfiles = {};
}

test('pozisyon dengesi: herkes kendi pozisyonunu alır, takımlar 5+5 ve her takımda her pozisyon bir kez', () => {
  const players = Array.from({ length: 10 }, (_, i) => ({ id: `x${i}`, elo: 900 + i * 40, role: ROLES[i % 5] }));
  for (let run = 0; run < 20; run++) {
    const { A, B, assign } = match.balanceWithRoles(players, 5, ROLES);
    assert.equal(A.length, 5);
    assert.equal(B.length, 5);
    assert.deepEqual([...A.map((id) => assign[id])].sort(), [...ROLES].sort());
    assert.deepEqual([...B.map((id) => assign[id])].sort(), [...ROLES].sort());
    for (const p of players) assert.equal(assign[p.id], p.role, `${p.id} kendi pozisyonunu almalı`);
  }
});

test('pozisyon dengesi: aynı pozisyonu isteyenler iki takıma bölünür, Fill boşlukları doldurur, ELO dengelenir', () => {
  const players = [
    { id: 'm1', elo: 1400, role: 'Mid' },
    { id: 'm2', elo: 1000, role: 'Mid' },
    ...Array.from({ length: 8 }, (_, i) => ({ id: `f${i}`, elo: 1000 + (i % 2 ? 50 : -50), role: 'Fill' })),
  ];
  const { A, B, assign } = match.balanceWithRoles(players, 5, ROLES);
  assert.equal(assign.m1, 'Mid');
  assert.equal(assign.m2, 'Mid');
  assert.notEqual(A.includes('m1'), A.includes('m2'), 'iki Mid oyuncusu farklı takımlarda olmalı');
  const sum = (ids) => ids.reduce((s, id) => s + players.find((p) => p.id === id).elo, 0);
  assert.ok(Math.abs(sum(A) - sum(B)) <= 420, 'ELO farkı makul olmalı');
  assert.throws(() => match.balanceWithRoles(players.slice(0, 8), 5, ROLES));
});

test('sıra: ilk kayıt sırayı 5v5 kanalında açar, pozisyon değişince oyuncu eklenmez, çıkan son kişi sırayı kapatır', async () => {
  reset();
  const first = await match.joinQueue(interactionFor('p1'), 'Mid', { riotId: 'Oyuncu#TR1' });
  assert.match(desc(first), /Sıraya girdiniz: Mid · 1\/10/);
  const [messageId, m] = queue();
  assert.equal(m.channelId, LOBBY);
  const card = messages.get(messageId).payloads.at(-1).embeds[0].toJSON();
  assert.equal(card.title, 'LoL 5v5 queue');
  assert.match(card.description, /Mid/);
  assert.match(card.description, /Oyuncu#TR1/, 'Riot ID sıra listesinde görünmeli');
  assert.equal(g().lolProfiles.p1.role, 'Mid');

  const again = await match.joinQueue(interactionFor('p1'), 'Top');
  assert.match(desc(again), /Pozisyonun \S+ oldu/);
  assert.equal(queue()[1].players.length, 1, 'aynı kişi iki kez sıraya girmemeli');
  assert.equal(queue()[1].prefs.p1, 'Top');

  await match.joinQueue(interactionFor('p2'), 'ADC');
  assert.match(desc(await match.leaveQueue(interactionFor('p2'))), /Sıradan çıktın/);
  assert.match(desc(await match.leaveQueue(interactionFor('p2'))), /Sırada değilsin ki/);
  await match.leaveQueue(interactionFor('p1'));
  assert.equal(queue(), undefined, 'boşalan sıra kapanmalı');
  assert.match(messages.get(messageId).payloads.at(-1).embeds[0].toJSON().title, /Cancelled/);
  assert.match(desc(await match.joinQueue(interactionFor('p3'), 'Kaleci')), /Geçersiz pozisyon/);
});

test('sıra: 10. kayıtta maç kendiliğinden başlar, takımlar pozisyonlara göre kurulur, yeni kayıt yeni sıra açar', async () => {
  reset();
  for (let i = 1; i <= 9; i++) await match.joinQueue(interactionFor(`p${i}`), ROLES[(i - 1) % 5]);
  const [messageId, m] = queue();
  assert.equal(m.players.length, 9);
  const last = await match.joinQueue(interactionFor('p10'), 'Support');
  assert.match(desc(last), /maç başladı/);
  assert.equal(g().matches[messageId].status,'playing');

  const started = g().matches[messageId];
  assert.equal(started.status, 'playing');
  assert.equal(started.teams.A.length, 5);
  assert.equal(started.teams.B.length, 5);
  for (const t of ['A', 'B']) assert.deepEqual(started.teams[t].map((id) => started.assign[id]).sort(), [...ROLES].sort());
  for (const id of started.players) assert.equal(started.assign[id], started.prefs[id], 'her oyuncu seçtiği pozisyonda olmalı');
  assert.ok(started.voice?.A && started.voice?.B, 'takım ses kanalları açılmalı');
  assert.equal(queue(), undefined, 'başlayan maç artık sıra değil');

  const busy = await match.joinQueue(interactionFor('p1'), 'Top');
  assert.match(desc(busy), /Zaten bir maçtasın/);
  await match.joinQueue(interactionFor('p11'), 'Top');
  const next = queue();
  assert.ok(next && next[0] !== messageId, 'yeni kayıt yeni bir sıra açmalı');
});

test('sıra: aynı anda gelen 12 kayıt tek sıra açar; 10 kişiyle maç başlar, kalan 2 kişi yeni sırada', async () => {
  reset();
  const before = new Set(Object.keys(g().matches));
  await Promise.all(Array.from({ length: 12 }, (_, i) => match.joinQueue(interactionFor(`p${i + 1}`), 'Fill')));
  const fresh = Object.entries(g().matches).filter(([id]) => !before.has(id));
  const playing = fresh.filter(([, m]) => m.status === 'playing');
  const waiting = fresh.filter(([, m]) => m.status === 'lobby');
  assert.equal(playing.length, 1);
  assert.equal(playing[0][1].players.length, 10);
  assert.equal(waiting.length, 1);
  assert.equal(waiting[0][1].players.length, 2);
});

test('/register: pozisyon yoksa seçici gösterir, kayıtlı pozisyonla direkt sıraya alır; hatalı Riot ID reddedilir', async () => {
  reset();
  const [reg, unreg] = register;
  const opts = (values) => ({ getString: (name) => values[name] ?? null });

  const first = interactionFor('p12', { options: opts({}) });
  await reg.execute(first);
  const picker = first.log[0][1];
  assert.equal(picker.components.length, 2);
  const labels = picker.components.flatMap((row) => row.toJSON().components.map((c) => c.label));
  assert.deepEqual(labels, [...ROLES, 'Fill']);

  const bad = interactionFor('p12', { options: opts({ rol: 'Mid', riot_id: 'yanlis' }) });
  await reg.execute(bad);
  assert.match(JSON.stringify(bad.log), /Ad#TAG/);

  const ok = interactionFor('p12', { options: opts({ rol: 'Jungle', riot_id: 'Kanka#TR1' }) });
  await reg.execute(ok);
  assert.match(desc(ok.log.at(-1)[1].embeds[0]), /Sıraya girdiniz: Jungle/);
  assert.equal(g().lolProfiles.p12.riotId, 'Kanka#TR1');

  await unreg.execute(interactionFor('p12'));
  const again = interactionFor('p12', { options: opts({}) });
  await reg.execute(again);
  assert.match(desc(again.log.at(-1)[1].embeds[0]), /Sıraya girdiniz: Jungle/, 'kayıtlı pozisyon hatırlanmalı');
});

test('sıra butonları: Join kayıtlı pozisyonla girer, seçici butonu pozisyonu kaydedip sıraya alır, LoL panel butonu sıraya yönlendirir', async () => {
  reset();
  const pick = interactionFor('p13', { message: { id: 'ephemeral' } });
  await match.button(pick, ['qpick', 'ADC']);
  assert.match(JSON.stringify(pick.log), /Sıraya girdiniz: ADC/);
  assert.equal(g().lolProfiles.p13.role, 'ADC');

  const panel = interactionFor('p14', { message: { id: 'panel' } });
  await match.button(panel, ['new', 'lol']);
  assert.equal(panel.log[0][0], 'reply', 'kayıtsız oyuncuya pozisyon seçici açılmalı');
  assert.equal(panel.log[0][1].components.length, 2);

  await match.leaveQueue(interactionFor('p13'));
  const join = interactionFor('p13', { message: { id: 'panel' } });
  await match.button(join, ['qjoin']);
  assert.match(JSON.stringify(join.log), /Sıraya girdiniz: ADC/);
});

test('sıra maçı: kaptanlar en yüksek ELOlu oyuncular, 8. kayıtta bir kez "2 yer kaldı" duyurusu, başlangıçta Riot ID listesi', async () => {
  reset();
  sent.length = 0;
  for (let i = 1; i <= 10; i++) {
    const p = match.getPlayer(g(), `p${i}`, 'lol');
    p.elo = 1000 + i * 10;
  }
  for (let i = 1; i <= 8; i++) await match.joinQueue(interactionFor(`p${i}`), ROLES[(i - 1) % 5], { riotId: i === 1 ? 'Ilk#TR1' : undefined });
  const nudges = () => sent.filter((p) => /2 yer kaldı/.test(p.content ?? ''));
  assert.equal(nudges().length, 1, '8. kayıtta duyuru yapılmalı');
  await match.leaveQueue(interactionFor('p8'));
  await match.joinQueue(interactionFor('p8'), 'Mid');
  assert.equal(nudges().length, 1, 'duyuru yalnızca bir kez yapılmalı');

  const [messageId] = queue();
  await match.joinQueue(interactionFor('p9'), 'Support');
  await match.joinQueue(interactionFor('p10'), 'Fill');
  const m = g().matches[messageId];
  assert.equal(m.status, 'playing');
  for (const [i, team] of ['A', 'B'].entries()) {
    const best = [...m.teams[team]].sort((a, b) => match.getPlayer(g(), b, 'lol').elo - match.getPlayer(g(), a, 'lol').elo)[0];
    assert.equal(m.captains[i], best, `Team ${team} kaptanı en yüksek ELOlu oyuncu olmalı`);
  }
  const start = sent.find((p) => /başladı/.test(p.content ?? ''));
  assert.match(start.content, /Riot ID: <@p1> Ilk#TR1/);
});

test('sıra maçı: kaptan sonucu girebilir, sonuç mesajında "Queue Again" butonu sıraya döndürür', async () => {
  const [messageId, m] = Object.entries(g().matches).find(([, x]) => x.queue && x.status === 'playing');
  sent.length = 0;
  const captain = interactionFor(m.captains[1], { message: { id: 'confirm' } });
  await match.button(captain, ['final', 'B', messageId]);
  assert.equal(g().matches[messageId].status, 'finished');
  const result = sent.find((p) => p.components?.length);
  const ids = result.components.flatMap((row) => row.toJSON().components.map((c) => c.custom_id));
  assert.deepEqual(ids, ['m:qjoin']);
  delete g().matches[messageId];
});

test('sıra zaman aşımı son kayıttan sayılır: eski ama yeni katılım almış sıra kapanmaz', async () => {
  reset();
  await match.joinQueue(interactionFor('p1'), 'Top');
  const [messageId, m] = queue();
  m.createdAt = Date.now() - 5 * 60 * 60 * 1000;
  m.lastJoinAt = Date.now() - 10 * 60 * 1000;
  const client = { guilds: { cache: new Map([[GUILD_ID, guild]]) } };
  await match.sweep(client);
  assert.ok(g().matches[messageId], 'son katılım yeniyse sıra açık kalmalı');
  m.lastJoinAt = Date.now() - 5 * 60 * 60 * 1000;
  await match.sweep(client);
  assert.equal(g().matches[messageId], undefined, 'uzun süre katılım olmazsa sıra kapanmalı');
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
  setImmediate(() => process.exit(0));
});

test('eski hazır kontrolü süresi dolsa bile 10 kişiyi tek seferde başlatır', async () => {
 reset();for(let n=1;n<=9;n++)await match.joinQueue(interactionFor('p'+n),'Fill');
 const [id,m]=queue();m.players.push('p10');m.prefs.p10='Fill';
 m.status='ready';m.readyIds=[];m.readyUntil=Date.now()-1000;
 const client={guilds:{cache:new Map([[guild.id,guild]])}};
 const before=sent.filter(x=>/başladı/.test(x.content??'')).length;
 await Promise.all([match.sweep(client),match.sweep(client)]);
 assert.equal(m.status,'playing');assert.equal(m.players.length,10);
 assert.equal(sent.filter(x=>/başladı/.test(x.content??'')).length,before+1);
 assert.ok(m.voice.A&&m.voice.B);
 assert.ok(sent.at(-1).components[0].toJSON().components[0].custom_id.startsWith('m:plan:'));
});
test('eksik oyunculu eski hazır kontrolü kimseyi atmadan sıraya döner',async()=>{
 reset();for(let n=1;n<=3;n++)await match.joinQueue(interactionFor('p'+n),'Fill');
 const [id,m]=queue();m.status='ready';m.readyIds=[];m.readyUntil=Date.now()-1000;
 await match.sweep({guilds:{cache:new Map([[guild.id,guild]])}});
 assert.equal(m.status,'lobby');assert.equal(m.players.length,3);
});
