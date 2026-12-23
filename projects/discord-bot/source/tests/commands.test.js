/**
 * Komutları ve J2C akışını sahte etkileşimlerle çalıştırır. Amaç: embed/buton/modal doğrulamaları
 * (discord.js bunları çalışma anında kontrol eder) ve yanlış özellik erişimleri yüzünden oluşacak hataları önceden yakalamak.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { Collection, EmbedBuilder, PermissionFlagsBits: P, PermissionsBitField } = require('discord.js');

// Avatar indirmeleri testte ağa çıkmasın.
global.fetch = async () => ({ ok: false });

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-cmd-test-${process.pid}-${Date.now()}.json`);

const store = require('../src/utils/store');
const ui = require('../src/utils/ui');
const { loadCommands } = require('../src/handler');

const GUILD_ID = 'g1';
const commands = loadCommands(new Collection());
const g = () => store.guild(GUILD_ID);

const botUser = { id: 'bot', displayName: 'Lobi', username: 'bot', displayAvatarURL: () => 'https://example.com/bot.png', tag: 'bot#0' };
ui.setBrand(botUser);

/** Gönderilen her payload'ı gerçekten serileştirerek discord.js doğrulamalarını tetikler. */
function validate(payload) {
  if (typeof payload === 'string' || !payload) return;
  for (const e of payload.embeds ?? []) {
    const json = (e instanceof EmbedBuilder ? e : new EmbedBuilder(e)).toJSON();
    const total = (json.title?.length ?? 0) + (json.description?.length ?? 0) + (json.fields ?? []).reduce((s, f) => s + f.name.length + f.value.length, 0);
    assert.ok(total <= 6000, 'embed 6000 karakteri aşıyor');
    for (const f of json.fields ?? []) assert.ok(f.name && f.value, 'boş alan');
  }
  for (const row of payload.components ?? []) row.toJSON();
}

const role = (id, position = 1, extra = {}) => ({ id, name: `rol-${id}`, position, managed: false, permissions: new PermissionsBitField(0n), toString: () => `<@&${id}>`, ...extra });
const topRole = role('top', 100);

const member = (id) => ({
  id,
  displayName: `Üye ${id}`,
  user: { id, username: id, displayName: `Üye ${id}`, tag: `${id}#0`, bot: false, displayAvatarURL: () => 'https://example.com/a.png', createdTimestamp: Date.now() - 86_400_000 * 400, toString: () => `<@${id}>` },
  voice: { channelId: null, setChannel: async () => {}, disconnect: async () => {} },
  roles: { cache: new Collection(), highest: role('low', 1), add: async () => {}, remove: async () => {} },
  displayAvatarURL: () => 'https://example.com/a.png',
  joinedTimestamp: Date.now() - 86_400_000 * 30,
  displayColor: 0,
  permissions: new PermissionsBitField(0n),
  toString: () => `<@${id}>`,
});

const members = new Collection(['u1', 'u2', 'u3'].map((id) => [id, member(id)]));
members.get('u2').permissions = new PermissionsBitField(P.Administrator);

const channelStore = new Collection();
const guild = {
  id: GUILD_ID,
  name: 'Test Sunucu',
  ownerId: 'u1',
  description: null,
  memberCount: 3,
  premiumTier: 0,
  premiumSubscriptionCount: 0,
  createdTimestamp: Date.now() - 86_400_000 * 900,
  maximumBitrate: 96000,
  iconURL: () => null,
  client: { user: botUser },
  roles: { everyone: { id: GUILD_ID, permissions: new PermissionsBitField(0n) }, highest: topRole, cache: new Collection([['top', topRole]]) },
  members: {
    me: { id: 'bot', roles: { highest: topRole }, permissions: new PermissionsBitField(P.Administrator) },
    cache: members,
    fetch: async (id) => id === undefined ? members : members.get(id) ?? null,
  },
  channels: {
    cache: channelStore,
    create: async (data) => {
      const ch = {
        id: `room${channelStore.size + 1}`,
        name: data.name,
        userLimit: data.userLimit ?? 0,
        parentId: data.parent,
        data,
        members: new Collection(),
        permissionOverwrites: { cache: new Collection(), edit: async () => {} },
        sent: [],
        send: async (p) => (validate(p), ch.sent.push(p)),
        messages: { fetch: async () => new Collection() },
        setName: async () => {},
        delete: async () => channelStore.delete(ch.id),
        isTextBased: () => true,
        isVoiceBased: () => true,
        guild,
      };
      channelStore.set(ch.id, ch);
      return ch;
    },
  },
};

function interactionFor(commandName, { sub, options = {}, user = 'u1', perms = true } = {}) {
  const log = [];
  const get = (name) => options[name] ?? null;
  const i = {
    client: { commands, user: botUser, guilds: { cache: new Collection([[GUILD_ID, guild]]) }, ws: { ping: 42 } },
    guild,
    guildId: GUILD_ID,
    channelId: 'text1',
    channel: { id: 'text1', send: async () => ({}), toString: () => '<#text1>' },
    commandName,
    user: members.get(user).user,
    member: members.get(user),
    memberPermissions: { has: () => perms },
    createdTimestamp: Date.now(),
    replied: false,
    deferred: false,
    log,
    options: {
      getSubcommand: () => sub,
      getString: (n) => get(n),
      getInteger: (n) => get(n),
      getBoolean: (n) => get(n),
      getUser: (n) => (get(n) ? members.get(get(n))?.user : null),
      getMember: (n) => (get(n) ? members.get(get(n)) : null),
      getRole: (n) => get(n),
      getChannel: (n) => get(n),
    },
    reply: async (p) => {
      validate(p);
      log.push(['reply', p]);
      i.replied = true;
      return { resource: { message: { createdTimestamp: Date.now(), react: async () => {} } } };
    },
    deferReply: async () => (i.deferred = true),
    editReply: async (p) => (validate(p), log.push(['editReply', p])),
    followUp: async (p) => (validate(p), log.push(['followUp', p])),
    showModal: async (modal) => log.push(['showModal', modal.toJSON()]),
  };
  return i;
}

async function run(name, opts) {
  const i = interactionFor(name, opts);
  await commands.get(name).execute(i);
  assert.ok(i.log.length > 0, `/${name} ${opts?.sub ?? ''} hiçbir şey yanıtlamadı`);
  return i;
}

const text = (i) => JSON.stringify(i.log.map(([, p]) => p.embeds?.map((e) => e.toJSON?.() ?? e) ?? p));

test('salt okunur komutlar hatasız yanıt veriyor', async () => {
  // Örnek veri
  g().levels.u1 = { xp: 120, level: 3, total: 40, voiceMin: 12, totalXp: 900 };
  g().levels.u2 = { xp: 10, level: 1, total: 4, voiceMin: 0, totalXp: 130 };
  g().economy.u1 = { balance: 2500, lastDaily: 0, lastWork: 0, streak: 0 };
  g().players.valorant = { u1: { elo: 1032, wins: 3, losses: 1, streak: 2, bestStreak: 2 }, u2: { elo: 968, wins: 1, losses: 3, streak: -2, bestStreak: 1 } };
  g().players.lol = { u1: { elo: 1100, wins: 5, losses: 0, streak: 5, bestStreak: 5 } };
  g().shop.push({ id: 'x', name: 'VIP', roleId: 'top', price: 5000 });

  const calls = [
    ['yardim'],
    ['ping'],
    ['bilgi'],
    ['sunucu'],
    ['kullanici'],
    ['avatar'],
    ['ayarlar', { sub: 'goster' }],
    ['guard', { sub: 'durum' }],
    ['guard', { sub: 'guvenli-liste' }],
    ['5v5', { sub: 'siralama', options: { oyun: 'valorant' } }],
    ['5v5', { sub: 'profil' }],
    ['rank'],
    ['seviye-siralama'],
    ['bakiye'],
    ['zenginler'],
    ['market', { sub: 'liste' }],
    ['cekilis', { sub: 'liste' }],
    ['j2c', { sub: 'liste' }],
    ['uyarilar', { options: { kullanici: 'u2' } }],
    ['hatirlatmalar'],
    ['zar'],
    ['zar', { options: { yuz: 20, adet: 4 } }],
    ['yazi-tura'],
    ['sihirli-top', { options: { soru: 'Bugün kazanır mıyız?' } }],
    ['sec', { options: { secenekler: 'pizza, burger, lahmacun' } }],
    ['tkm', { options: { secim: 'tas' } }],
    ['ship', { options: { kisi1: 'u2' } }],
    ['gunluk'],
    ['calis'],
    ['slot', { options: { bahis: 100 } }],
    ['yazitura', { options: { bahis: 50, secim: 'yazi' } }],
  ];
  for (const [name, opts] of calls) {
    const i = await run(name, opts);
    assert.doesNotMatch(text(i), /Bir şeyler patladı/, `/${name} hata döndürdü`);
  }
});

test('ekonomi: günlük ödül bakiyeye işlenir, bekleme süresi uygulanır', async () => {
  const before = g().economy.u2?.balance ?? 100;
  const first = await run('gunluk', { user: 'u2' });
  assert.match(text(first), /Günlük ödül/);
  assert.ok(g().economy.u2.balance > before);
  const second = await run('gunluk', { user: 'u2' });
  assert.match(text(second), /Günlük ödülü aldın/);
});

test('ekonomi: yetersiz bakiyeyle bahis ve para gönderme reddedilir', async () => {
  g().economy.u3 = { balance: 20, lastDaily: 0, lastWork: 0, streak: 0 };
  assert.match(text(await run('slot', { user: 'u3', options: { bahis: 100 } })), /Yetersiz bakiye/);
  assert.match(text(await run('gonder', { user: 'u3', options: { kullanici: 'u1', miktar: 500 } })), /Yetersiz bakiye/);
  const ok = await run('gonder', { user: 'u1', options: { kullanici: 'u3', miktar: 100 } });
  assert.match(text(ok), /gönderdin/);
  assert.equal(g().economy.u3.balance, 120);
});

test('AFK, hatırlatıcı ve uyarı kayıtları saklanır', async () => {
  await run('afk', { options: { sebep: 'Maçtayım' } });
  assert.equal(g().afk.u1.reason, 'Maçtayım');
  await run('hatirlat', { options: { sure: '10m', mesaj: 'Çay demle' } });
  assert.equal(g().reminders.length, 1);
  assert.match(text(await run('hatirlat', { options: { sure: 'abc', mesaj: 'x' } })), /geçersiz/);
});

test('modal açan komutlar geçerli modal üretir (embed, ticket)', async () => {
  const embed = await run('embed', { options: {} });
  const modal = embed.log[0][1];
  assert.equal(modal.components.length, 4);
  assert.match(modal.custom_id, /^u:embed:/);

  const tickets = require('../src/features/tickets');
  g().settings.ticketRole = 'top';
  const click = interactionFor('x', {});
  await tickets.button(click, ['open']);
  assert.equal(click.log[0][0], 'showModal');
  assert.equal(click.log[0][1].custom_id, 't:form');

  const payload = tickets.renderTicket({ ownerId: 'u1', number: 7, subject: 'Konu', description: 'Açıklama', createdAt: Date.now() });
  validate(payload);
  assert.equal(payload.components[0].components.length, 2);
});

test('çekiliş: katıl / ayrıl / bitir', async () => {
  const giveaways = require('../src/features/giveaways');
  const gw = { channelId: 'text1', prize: 'Nitro', endsAt: Date.now() + 60_000, winners: 1, hostId: 'u1', roleId: null, entries: [], ended: false, winnerIds: [] };
  g().giveaways.m1 = gw;
  validate(giveaways.render(gw));

  const join = (uid) => {
    const i = interactionFor('x', { user: uid });
    i.message = { id: 'm1' };
    i.update = async (p) => (validate(p), i.log.push(['update', p]));
    return giveaways.button(i, ['join']).then(() => i);
  };
  await join('u2');
  await join('u3');
  assert.deepEqual(gw.entries, ['u2', 'u3']);
  await join('u2');
  assert.deepEqual(gw.entries, ['u3'], 'ikinci tıklama çekilişten çıkarmalı');

  const textChannel = { messages: { fetch: async () => ({ edit: async (p) => validate(p) }) }, send: async () => ({}) };
  guild.channels.cache.set('text1', textChannel);
  await giveaways.finish({ guilds: { cache: new Map([[GUILD_ID, guild]]) } }, GUILD_ID, 'm1');
  assert.equal(gw.ended, true);
  assert.deepEqual(gw.winnerIds, ['u3']);
  validate(giveaways.render(gw));
});

test('J2C: oda açılır, panel gönderilir, sahip değişir, boşalınca silinir', async () => {
  const j2c = require('../src/features/j2c');
  g().j2cCreators.creator = { categoryId: 'cat', limit: 0 };

  const joinCreator = async (id) => {
    const m = members.get(id);
    m.voice.channelId = 'creator';
    m.voice.setChannel = async (ch) => {
      m.voice.channelId = ch.id;
      ch.members.set(m.id, m);
    };
    await j2c.onVoiceStateUpdate({ guild, channelId: null, member: m }, { guild, channelId: 'creator', channel: { guild, parentId: 'cat' }, member: m });
  };

  await joinCreator('u1');
  const [roomId] = Object.keys(g().j2cRooms);
  assert.ok(roomId, 'oda kaydı oluşmalı');
  const room = channelStore.get(roomId);
  assert.equal(g().j2cRooms[roomId].ownerId, 'u1');
  assert.equal(room.sent.length, 1, 'kontrol paneli gönderilmeli');
  assert.equal(room.sent[0].components.length, 2);

  // İkinci kişi odaya girer, sahip çıkar -> sahiplik devredilir
  room.members.set('u2', members.get('u2'));
  room.members.delete('u1');
  await j2c.onVoiceStateUpdate({ guild, channelId: roomId, channel: room, id: 'u1', member: members.get('u1') }, { guild, channelId: null, member: members.get('u1') });
  assert.equal(g().j2cRooms[roomId].ownerId, 'u2');

  // Son kişi de çıkınca oda silinir
  room.members.delete('u2');
  await j2c.onVoiceStateUpdate({ guild, channelId: roomId, channel: room, id: 'u2', member: members.get('u2') }, { guild, channelId: null, member: members.get('u2') });
  assert.equal(g().j2cRooms[roomId], undefined);
  assert.equal(channelStore.has(roomId), false);
});

test('J2C panel: yetkisiz kişi kontrol edemez', async () => {
  const j2c = require('../src/features/j2c');
  const room = await guild.channels.create({ name: 'oda', parent: 'cat' });
  g().j2cRooms[room.id] = { ownerId: 'u1', createdAt: Date.now() };
  const i = interactionFor('x', { user: 'u2', perms: false });
  i.channel = room;
  await j2c.button(i, ['lock']);
  assert.match(text(i), /sadece oda sahibi/);
});

test('guard: yapılandırma varsayılanları ve güvenli liste', () => {
  const guard = require('../src/features/guard');
  const cfg = guard.config(GUILD_ID);
  assert.equal(cfg.enabled, false);
  assert.equal(cfg.punishment, 'ban');
  assert.ok(Object.keys(guard.MODULES).every((k) => cfg.modules[k] === true));

  cfg.whitelistUsers.push('u3');
  assert.equal(guard.isTrusted(guild, cfg, 'u1'), true, 'sunucu sahibi muaf');
  assert.equal(guard.isTrusted(guild, cfg, 'bot'), true, 'botun kendisi muaf');
  assert.equal(guard.isTrusted(guild, cfg, 'u3'), true, 'güvenli listedeki muaf');
  assert.equal(guard.isTrusted(guild, cfg, 'u2'), false, 'diğerleri muaf değil');
});

test('guard komutu: yalnızca sunucu sahibi ayar değiştirebilir', async () => {
  const denied = await run('guard', { sub: 'sistem', user: 'u2', options: { durum: 'on' } });
  assert.match(text(denied), /yalnızca \*\*sunucu sahibi\*\*/);
  assert.equal(g().guard.enabled, false);
  const allowed = await run('guard', { sub: 'sistem', user: 'u1', options: { durum: 'on' } });
  assert.match(text(allowed), /açıldı/);
  assert.equal(g().guard.enabled, true);
});

test('yardım menüsü: tüm komut kategorileri tanımlı ve sıralı', () => {
  const help = require('../src/features/help');
  for (const cmd of commands.values()) {
    assert.ok(help.CATEGORY_ORDER.includes(cmd.category), `"${cmd.category}" kategorisi CATEGORY_ORDER içinde yok (/${cmd.data.name})`);
    assert.ok(help.BLURBS[cmd.category], `"${cmd.category}" kategorisinin açıklaması yok`);
  }
});

test('görsel kartlar geçerli PNG üretir (uzun ad, Türkçe karakter, boş veri)', async () => {
  const cards = require('../src/utils/cards');
  assert.equal(cards.available(), true);
  // Hoş geldin ve level up kartları animasyonlu GIF olabilir (BRAND_ANIMATED); ikisi de geçerli görsel.
  const isPng = (buf) => Buffer.isBuffer(buf) && (buf.subarray(1, 4).toString() === 'PNG' || buf.subarray(0, 4).toString() === 'GIF8');
  const longName = 'Çağrı Öztürk-Şahin İğdır '.repeat(8);

  assert.ok(isPng(await cards.rank({ name: longName, avatarUrl: null, level: 120, xp: 99999, need: 100000, position: 12, totalXp: 5_000_000, messages: 123456, voiceMin: 98765 })));
  assert.ok(isPng(await cards.rank({ name: 'A', avatarUrl: 'https://example.com/yok.png', level: 0, xp: 0, need: 100, position: 1, totalXp: 0, messages: 0, voiceMin: 0 })));
  assert.ok(isPng(await cards.welcome({ name: longName, avatarUrl: null, server: longName, count: 1 })));
  assert.ok(isPng(await cards.profile({ name: 'Boş', avatarUrl: null, games: [] })));
  const game = (name) => ({ name, tier: { name: 'Elmas', color: 0x4f8cff, level: 5 }, elo: 1500, wins: 0, losses: 0, form: [] });
  assert.ok(isPng(await cards.profile({ name: longName, avatarUrl: null, games: [game('Valorant'), game('LoL'), game('Genel')] })));
  const rows = Array.from({ length: 10 }, (_, i) => ({ rank: i + 1, name: longName, avatarUrl: null, main: '1.234', unit: 'ELO', sub: 'Elmas • 3G 1M' }));
  assert.ok(isPng(await cards.leaderboard({ category: '5v5', title: 'Sıralama', rows, page: 1, pages: 3 })));
  const team = Array.from({ length: 5 }, (_, i) => ({ name: longName, avatarUrl: null, elo: 1000 + i, delta: i % 2 ? -16 : 16 }));
  assert.ok(isPng(await cards.matchResult({ category: 'Maç sonucu', title: 'Valorant 5v5 • #1', subtitle: 'Ascent', winner: 'B', teams: { A: team, B: team } })));
});

test('yeni görseller: marka, banner, seviye atlama, cüzdan, maç başlangıç ve sohbet kartı geçerli PNG', async () => {
  const cards = require('../src/utils/cards');
  // Hoş geldin ve level up kartları animasyonlu GIF olabilir (BRAND_ANIMATED); ikisi de geçerli görsel.
  const isPng = (buf) => Buffer.isBuffer(buf) && (buf.subarray(1, 4).toString() === 'PNG' || buf.subarray(0, 4).toString() === 'GIF8');
  const longName = 'Çağrı Öztürk-Şahin İğdır '.repeat(6);
  assert.ok(isPng(cards.logo(512)));
  assert.ok(isPng(cards.brandBanner({ name: longName, tagline: longName })));
  assert.ok(isPng(cards.banner({ category: 'Destek', title: longName, subtitle: longName })));
  assert.ok(isPng(cards.banner({ category: '5v5', title: 'Maç Merkezi', split: true })));
  assert.equal(cards.banner({ category: 'A', title: 'B' }), cards.banner({ category: 'A', title: 'B' }), 'aynı banner önbellekten gelmeli');
  assert.ok(isPng(await cards.levelUp({ name: longName, avatarUrl: null, level: 1234, reward: longName })));
  assert.ok(isPng(await cards.levelUp({ name: 'A', avatarUrl: null, level: 1 })));
  assert.ok(isPng(await cards.wallet({ name: longName, avatarUrl: null, balance: 99_999_999_999, position: 1, streak: 0 })));
  const team = Array.from({ length: 5 }, (_, i) => ({ name: longName, avatarUrl: null, elo: 1000 + i, role: i % 2 ? 'Mid' : undefined }));
  assert.ok(isPng(await cards.matchResult({ phase: 'start', category: 'Maç başladı', title: 'LoL 5v5', teams: { A: team, B: team } })));
  const stage = { name: 'Tanıdık', closeness: 60, from: 25, to: 100, style: 'Mesafeli ve flörtöz', streak: 3, days: 4, messages: 50, hasNotes: false };
  assert.ok(isPng(await cards.companionCard({ name: longName, ...stage })));
  assert.ok(isPng(await cards.companionCard({ name: 'Luna', ...stage, closeness: 900, from: 500, to: null })));
});

test('paneller banner görseliyle gelir ve görsel eke bağlanır', async () => {
  const matchPanel = await require('../src/features/match').panelPayload(guild);
  assert.equal(matchPanel.files[0].name, 'panel.png');
  assert.equal(matchPanel.embeds[0].toJSON().image.url, 'attachment://panel.png');
  assert.equal(matchPanel.components[0].components.length, 3);

  const ticketPanel = await require('../src/features/tickets').panelPayload(guild, { title: 'Yardım' });
  assert.equal(ticketPanel.files[0].name, 'destek.png');
  assert.equal(ticketPanel.embeds[0].toJSON().image.url, 'attachment://destek.png');
  assert.equal(ticketPanel.components[0].components[0].toJSON().custom_id, 't:open');
});

test('/bakiye cüzdan kartı üretir; seviye atlama kartı gönderilir', async () => {
  const wallet = await run('bakiye');
  const [, payload] = wallet.log.at(-1);
  assert.equal(payload.files[0].name, 'cuzdan.png');

  const leveling = require('../src/features/leveling');
  const sent = [];
  const member = members.get('u1');
  member.guild = guild;
  g().levelRoles[5] = 'top';
  await leveling.announce(member, g(), 5, { isTextBased: () => true, send: async (p) => sent.push(p) });
  assert.equal(sent.length, 1);
  assert.match(sent[0].files[0].name, /^seviye\.(png|gif)$/);
  assert.match(sent[0].content, /5\. levele çıktı/);
  assert.deepEqual(sent[0].allowedMentions, { parse: [] }, 'seviye atlamada kimse etiketlenmemeli (bildirim yağmuru olmasın)');
  delete g().levelRoles[5];
});

test('sayfalı sıralama: sayfa sınırları, düğme durumları ve kart eki', async () => {
  const pager = require('../src/features/pager');
  g().players.valorant = Object.fromEntries(Array.from({ length: 25 }, (_, i) => [`p${i}`, { elo: 2000 - i * 10, wins: 10, losses: i, streak: 0, bestStreak: 0 }]));

  const first = await pager.build(guild, 'elo', 'valorant', 1);
  assert.equal(first.files.length, 1);
  assert.deepEqual(first.attachments, []);
  const [prev, label, next] = first.components[0].components.map((b) => b.toJSON());
  assert.equal(prev.disabled, true);
  assert.equal(label.label, '1 / 3');
  assert.equal(next.disabled, false);
  assert.equal(next.custom_id, 'p:elo:valorant:2');

  const last = await pager.build(guild, 'elo', 'valorant', 99);
  const lastButtons = last.components[0].components.map((b) => b.toJSON());
  assert.equal(lastButtons[1].label, '3 / 3', 'taşan sayfa en son sayfaya sabitlenir');
  assert.equal(lastButtons[2].disabled, true);

  g().players.lol = {};
  assert.match((await pager.build(guild, 'elo', 'lol', 1)).empty, /henüz maç oynanmamış/);
  assert.ok(await pager.build(guild, 'lvl', undefined, 1));
  assert.ok(await pager.build(guild, 'eco', undefined, 1));
  assert.equal(await pager.build(guild, 'bilinmeyen', undefined, 1), null);
});

test('LP sıralaması eski LoL puanlarını kullanır, oynanmayanları dışlar ve sonuç değişimini yansıtır', async () => {
  const pager = require('../src/features/pager');
  const cards = require('../src/utils/cards');
  const previous = g().players.lol, original = cards.leaderboard;
  let captured;
  cards.leaderboard = async payload => { captured = payload; return null; };
  try {
    g().players.lol = { a: { elo: 1016, wins: 1, losses: 0 }, b: { elo: 984, wins: 0, losses: 1 }, c: { elo: 2000, wins: 0, losses: 0 } };
    await pager.build(guild, 'lp', 'lol', 1);
    assert.deepEqual(captured.rows.map(r => r.id), ['a', 'b']);
    assert.equal(captured.rows[0].unit, 'LP');
    assert.match(captured.rows[0].sub, /%100 WR/);
    g().players.lol.b.elo = 1050;
    await pager.build(guild, 'lp', 'lol', 1);
    assert.equal(captured.rows[0].id, 'b');
  } finally { g().players.lol = previous; cards.leaderboard = original; }
});

test('moderasyon case sistemi: numaralı kayıt ve /sicil', async () => {
  const cases = require('../src/features/cases');
  const a = cases.record(GUILD_ID, { type: 'warn', userId: 'u3', modId: 'u1', reason: 'Spam' });
  const b = cases.record(GUILD_ID, { type: 'timeout', userId: 'u3', modId: 'u1', reason: 'Küfür', extra: '1 saat' });
  assert.equal(b, a + 1);
  assert.equal(cases.forUser(GUILD_ID, 'u3').length, 2);
  const out = await run('sicil', { options: { kullanici: 'u3' } });
  const body = text(out);
  assert.match(body, /Spam/);
  assert.match(body, /Susturma/);
  assert.match(body, /1 saat/);
});

test('J2C kalıcı tercihler: ad, limit, kilit ve gizlilik sonraki odaya uygulanır; şablon çalışır', async () => {
  const j2c = require('../src/features/j2c');
  g().j2cCreators.creator = { categoryId: 'cat', limit: 0, template: '🎧 {user} Odası' };
  delete g().j2cPrefs.u3;

  const join = async (id) => {
    const m = members.get(id);
    m.voice.setChannel = async (ch) => {
      m.voice.channelId = ch.id;
      ch.members.set(m.id, m);
    };
    await j2c.onVoiceStateUpdate({ guild, channelId: null, member: m }, { guild, channelId: 'creator', channel: { guild, parentId: 'cat' }, member: m });
    return [...channelStore.values()].filter((c) => c.data?.reason?.includes(id)).at(-1) ?? [...channelStore.values()].at(-1);
  };

  const first = await join('u3');
  assert.equal(first.data.name, '🎧 Üye u3 Odası', 'şablondaki {user} değişmeli');
  assert.equal(first.data.permissionOverwrites.length, 1, 'tercih yokken herkese açık');

  g().j2cPrefs.u3 = { name: 'Benim Yerim', limit: 4, locked: true, hidden: true };
  members.get('u3').voice.channelId = null;
  first.members.clear();
  await j2c.onVoiceStateUpdate({ guild, channelId: first.id, channel: first, id: 'u3', member: members.get('u3') }, { guild, channelId: null, member: members.get('u3') });
  await new Promise((r) => setTimeout(r, 3100)); // oda açma bekleme süresi

  const second = await join('u3');
  assert.equal(second.data.name, 'Benim Yerim');
  assert.equal(second.data.userLimit, 4);
  const everyoneRule = second.data.permissionOverwrites.find((o) => o.id === GUILD_ID);
  assert.ok(everyoneRule, 'kilit/gizlilik için herkese kural eklenmeli');
  assert.deepEqual(everyoneRule.deny.map(String).sort(), [String(P.Connect), String(P.ViewChannel)].sort());
});

test('/kurulum: kanalları kurar, ayarları kaydeder, tekrar çalıştırınca atlar', async () => {
  for (const key of ['logChannel', 'voiceLogChannel', 'guardLogChannel', 'matchCategory', 'matchChannel', 'matchLobbyVoice', 'levelChannel', 'ticketCategory', 'ticketRole', 'ticketLog', 'welcomeChannel']) delete g().settings[key];
  g().j2cCreators = {};
  const staff = role('staff', 5);

  const first = await run('kurulum', { options: { yetkili_rol: staff } });
  const out = text(first);
  for (const part of ['Günlükler', 'Özel odalar', '5v5', 'Seviye', 'Ticket', 'Karşılama']) assert.match(out, new RegExp(part));
  assert.doesNotMatch(out, /Hata:/);
  const s = g().settings;
  for (const key of ['logChannel', 'voiceLogChannel', 'guardLogChannel', 'matchCategory', 'matchChannel', 'matchLobbyVoice', 'levelChannel', 'ticketCategory', 'ticketLog', 'welcomeChannel']) assert.ok(s[key], `${key} ayarlanmalı`);
  assert.equal(channelStore.get(s.levelChannel)?.name, 'level', 'level up bildirimleri için level kanalı açılmalı');
  assert.equal(s.ticketRole, 'staff');
  assert.equal(Object.keys(g().j2cCreators).length, 1);

  const before = channelStore.size;
  const second = await run('kurulum', { options: { yetkili_rol: staff } });
  assert.match(text(second), /Zaten kurulu/);
  assert.equal(channelStore.size, before, 'ikinci çalıştırma yeni kanal açmamalı');

  // Ticket yetkili rolü olmadan atlanır
  delete g().settings.ticketCategory;
  const third = await run('kurulum', { options: { ticket: true } });
  assert.match(text(third), /yetkili_rol/);
});

test('/kurulum: kapatılan bölüm (setupSkip) varsayılan kurulumda atlanır, açıkça istenince kurulur', async () => {
  const staff = role('staff', 5);
  delete g().settings.ticketCategory;
  g().settings.setupSkip = ['ticket'];
  const skipped = await run('kurulum', { options: { yetkili_rol: staff } });
  assert.doesNotMatch(text(skipped), /Ticket/);
  assert.equal(g().settings.ticketCategory, undefined, 'kapatılan ticket yeniden kurulmamalı');

  const forced = await run('kurulum', { options: { ticket: true, yetkili_rol: staff } });
  assert.match(text(forced), /Ticket/);
  assert.ok(g().settings.ticketCategory, 'açıkça istenince kurulmalı');
  assert.deepEqual(g().settings.setupSkip, [], 'açıkça kurulan bölüm atlama listesinden çıkmalı');
});

test('/guard tara: riskli rol, yönetici bot ve uyarıları listeler', async () => {
  const risky = role('adm', 50, { permissions: new PermissionsBitField(P.Administrator), members: new Collection([['u2', members.get('u2')]]) });
  guild.roles.cache.set('adm', risky);
  members.get('u3').user.bot = true;
  members.get('u3').permissions = new PermissionsBitField(P.Administrator);
  g().guard.enabled = false;

  const out = await run('guard', { sub: 'tara', user: 'u1' });
  const body = text(out);
  assert.match(body, /Güvenlik taraması/);
  assert.match(body, /<@&adm>/);
  assert.match(body, /Yönetici yetkili bot hesapları \(1\)/);
  assert.match(body, /Guard sistemi kapalı/);

  members.get('u3').user.bot = false;
  members.get('u3').permissions = new PermissionsBitField(0n);
  guild.roles.cache.delete('adm');
});

test('veri yedekleme: kopya alınır ve eski yedekler silinir', () => {
  const fs = require('node:fs');
  store.save();
  store.flush();
  const dir = path.join(path.dirname(process.env.BOT_DB_FILE), 'backups');
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  for (const name of ['db-20200101-0000.json', 'db-20200102-0000.json', 'db-20200103-0000.json']) fs.writeFileSync(path.join(dir, name), '{}');

  const target = store.backup(2);
  assert.ok(fs.existsSync(target));
  const left = fs.readdirSync(dir).sort();
  assert.equal(left.length, 2, 'yalnızca son 2 yedek kalmalı');
  assert.ok(left.includes(path.basename(target)));
  assert.equal(JSON.parse(fs.readFileSync(target, 'utf8')).guilds[GUILD_ID] !== undefined, true);
  fs.rmSync(dir, { recursive: true, force: true });
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
  setImmediate(() => process.exit(0));
});
