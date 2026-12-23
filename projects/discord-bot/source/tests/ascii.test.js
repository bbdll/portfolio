/** ASCII stili (BRAND_STYLE=ascii, varsayılan): ASCII portreler + minimalist tipografi. Stil modül yüklenirken seçildiği için ayrı dosyada denenir. */
process.env.BRAND_STYLE = 'ascii';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createCanvas, loadImage } = require('@napi-rs/canvas');

const cards = require('../src/utils/cards');
const { brand } = require('../src/config');

global.fetch = async () => ({ ok: false });

// Hoş geldin ve level up kartları animasyonlu GIF olabilir (BRAND_ANIMATED); ikisi de geçerli görsel.
const isPng = (b) => Buffer.isBuffer(b) && (b.subarray(1, 4).toString() === 'PNG' || b.subarray(0, 4).toString() === 'GIF8');

async function pixels(png, width) {
  const img = await loadImage(png);
  const w = width ?? img.width;
  const h = Math.round((img.height / img.width) * w);
  const canvas = createCanvas(w, h);
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, w, h);
  return ctx.getImageData(0, 0, w, h).data;
}

const colorful = (data) => {
  let n = 0;
  for (let i = 0; i < data.length; i += 4) {
    const max = Math.max(data[i], data[i + 1], data[i + 2]);
    const min = Math.min(data[i], data[i + 1], data[i + 2]);
    if (data[i + 3] >= 200 && max > 0 && (max - min) / max >= 0.3 && max / 255 >= 0.22) n++;
  }
  return n;
};

const darkRatio = (data) => {
  let dark = 0;
  for (let i = 0; i < data.length; i += 4) if (data[i] * 0.3 + data[i + 1] * 0.59 + data[i + 2] * 0.11 < 24) dark++;
  return dark / (data.length / 4);
};

const team = (n = 5) => Array.from({ length: n }, (_, i) => ({ name: `Oyuncu ${i}`, avatarUrl: null, elo: 1000 + i * 15, delta: i % 2 ? -16 : 16, role: ['Top', 'Jungle', 'Mid', 'ADC', 'Support'][i] }));
const tiers = [
  { name: 'Bronze', level: 1 },
  { name: 'Diamond', level: 5 },
  { name: 'Legend', level: 6 },
];

async function sample() {
  return {
    rank: await cards.rank({ name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 }),
    welcome: await cards.welcome({ name: 'Çağrı', avatarUrl: null, server: 'Sunucu', count: 1284 }),
    profile: await cards.profile({
      name: 'Yiğit',
      avatarUrl: null,
      games: tiers.map((tier, i) => ({ name: ['Valorant', 'LoL', 'General'][i], tier, elo: 1000 + i * 200, wins: 10 + i, losses: 5, form: ['W', 'L', 'W', 'W', 'L'] })),
    }),
    leaderboard: await cards.leaderboard({ category: '5v5', title: 'Valorant Leaderboard', rows: team(8).map((p, i) => ({ rank: i + 1, name: p.name, avatarUrl: null, main: '1.234', unit: 'ELO', sub: 'Diamond • 3W 1L' })), page: 1, pages: 2 }),
    result: await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5 • #12', subtitle: 'Ascent • Attack: Team A Defense: Team B', winner: 'A', teams: { A: team(), B: team() } }),
    start: await cards.matchResult({ phase: 'start', category: 'Match Started', title: 'LoL 5v5', teams: { A: team(), B: team() } }),
    levelUp: await cards.levelUp({ name: 'Çağrı', avatarUrl: null, level: 12, reward: 'Active' }),
    wallet: await cards.wallet({ name: 'Yiğit', avatarUrl: null, balance: 12345, position: 2, streak: 3 }),
    companion: await cards.companionCard({ name: 'Luna', style: 'Mesafeli ve flörtöz', stage: 'Tanıdık', closeness: 60, from: 25, to: 100, streak: 3, days: 4, messages: 50, hasNotes: true }),
    banner: cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Subtitle', split: true }),
    bannerTr: cards.banner({ category: 'Destek', title: 'Destek Talebi', locale: 'tr-TR' }),
    logo: cards.logo(512),
    brandBanner: cards.brandBanner({ name: 'Bot', tagline: 'Slogan • Özel Odalar • Koruma • Sohbet' }),
  };
}

test('ascii stili seçildi', () => {
  assert.equal(brand.style, 'ascii');
});

test('ascii: tüm kartlar geçerli görsel, renkli ve zemin koyu', async () => {
  for (const [name, png] of Object.entries(await sample())) {
    assert.ok(isPng(png), `${name}: PNG/GIF değil`);
    const data = await pixels(png, 400);
    assert.ok(colorful(data) > 0, `${name}: renkli ASCII bekleniyordu`);
    const ratio = darkRatio(data);
    assert.ok(ratio > 0.4, `${name}: zemin koyu değil (${ratio.toFixed(2)})`);
  }
});

test('ascii: görseller kararlı (aynı veri aynı çıktı) ve yüksek çözünürlüklü', async () => {
  const input = { name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 };
  const a = await cards.rank(input);
  const b = await cards.rank(input);
  assert.ok(a.equals(b), 'doku sabit tohumlu olmalı');
  const img = await loadImage(a);
  assert.ok(img.width >= 1200, `kart keskin olmalı (${img.width}px)`);
});

test('ascii: renkli profil fotoğrafı renkleriyle ASCII olarak çizilir', async () => {
  const src = createCanvas(64, 64);
  const sctx = src.getContext('2d');
  sctx.fillStyle = '#3478f6';
  sctx.fillRect(0, 0, 64, 64);
  const colorPng = src.toBuffer('image/png');
  const previous = global.fetch;
  global.fetch = async () => ({ ok: true, arrayBuffer: async () => colorPng });
  try {
    const png = await cards.wallet({ name: 'X', avatarUrl: 'https://example.com/blue-avatar.png', balance: 1, position: 1, streak: 0 });
    const data = await pixels(png, 640);
    let blue = 0;
    for (let i = 0; i < data.length; i += 4) if (data[i + 2] > 120 && data[i + 2] > data[i] * 1.6) blue++;
    assert.ok(blue > 500, `mavi avatar mavi karakterlerle çizilmeli (${blue} mavi piksel)`);
  } finally {
    global.fetch = previous;
  }
});

test('ascii: uç durumlar (uzun isimler, 3 haneli seviye, boş profil, az oyuncu, uzun başlık) çökmez', async () => {
  const long = 'Çok Uzun Bir Kullanıcı Adı Ve Daha Da Uzun Soyadı Burada Biter';
  const out = [
    await cards.rank({ name: long, avatarUrl: null, level: 123, xp: 0, need: 100, position: 1234, totalXp: 99999999, messages: 99999999, voiceMin: 99999999 }),
    await cards.welcome({ name: long, avatarUrl: null, server: long.repeat(3), count: 1234567 }),
    await cards.profile({ name: long, avatarUrl: null, games: [] }),
    await cards.profile({ name: long, avatarUrl: null, games: [{ name: 'General', tier: { name: 'Legend', level: 6 }, elo: 99999, wins: 0, losses: 0, form: [] }] }),
    await cards.leaderboard({ category: '5v5', title: 'Leaderboard', rows: [] }),
    await cards.leaderboard({ category: 'Level', title: long, rows: [{ rank: 1, name: long, avatarUrl: null, main: '123.456.789', unit: 'XP', sub: long }] }),
    await cards.matchResult({ category: 'Match Result', title: long, subtitle: long.repeat(3), winner: 'B', teams: { A: team(2), B: team(3) } }),
    await cards.levelUp({ name: long, avatarUrl: null, level: 1000, reward: long }),
    await cards.levelUp({ name: 'X', avatarUrl: null, level: 2 }),
    await cards.wallet({ name: long, avatarUrl: null, balance: 123456789012, position: 99, streak: 0 }),
    await cards.wallet({ name: 'X', avatarUrl: null, balance: 0, position: 1, streak: 30 }),
    await cards.companionCard({ name: long, style: long, stage: 'Sevgili', closeness: 400, from: 250, to: null, streak: 0, days: 0, messages: 0, hasNotes: false }),
    cards.banner({ category: long, title: long, subtitle: long.repeat(3), locale: 'tr-TR' }),
    cards.banner({ category: 'A', title: 'Valorant 5v5', split: false }),
    cards.brandBanner({ name: long, tagline: Array.from({ length: 8 }, (_, i) => `Özellik ${i}`).join(' • ') }),
    cards.logo(128),
  ];
  for (const png of out) assert.ok(isPng(png));
});

test('ascii: logo karakterlerden oluşan ">_" imleci; ortası parlak, köşeler koyu', async () => {
  const data = await pixels(cards.logo(512), 256);
  const lum = (x0, y0, w = 24) => {
    let sum = 0;
    for (let y = y0; y < y0 + w; y++) for (let x = x0; x < x0 + w; x++) sum += data[(y * 256 + x) * 4];
    return sum / (w * w);
  };
  assert.ok(lum(60, 110, 30) > lum(0, 0, 16) * 3, '">" işareti zeminden parlak olmalı');
  assert.ok(lum(0, 0, 16) < 60, 'köşe koyu olmalı');
});

test('ascii: varsayılan stil ascii', () => {
  const { spawnSync } = require('node:child_process');
  const path = require('node:path');
  const env = { ...process.env };
  delete env.BRAND_STYLE;
  const out = spawnSync(process.execPath, ['-e', "console.log(require('./src/config').brand.style)"], { cwd: path.join(__dirname, '..'), env, encoding: 'utf8' });
  assert.equal(out.stdout.trim(), 'ascii');
});

/** GIF'teki kare sayısı (Graphic Control Extension bloklarını sayar) ve döngü (NETSCAPE2.0) bilgisi. */
const gifInfo = (b) => ({ frames: b.toString('latin1').split('\x21\xf9\x04').length - 1, loops: b.includes(Buffer.from('NETSCAPE2.0')) });

test('ascii: hoş geldin ve level up animasyonlu GIF; birden çok kare, sonsuz döngü, 3 MB altında, kararlı', async () => {
  const welcome = () => cards.welcome({ name: 'Çağrı', avatarUrl: null, server: 'Sunucu', count: 1284 });
  const levelUp = () => cards.levelUp({ name: 'Çağrı', avatarUrl: null, level: 12, reward: 'Active' });
  for (const [name, make] of [['welcome', welcome], ['levelUp', levelUp]]) {
    const gif = await make();
    assert.equal(gif.subarray(0, 6).toString(), 'GIF89a', `${name}: GIF değil`);
    const info = gifInfo(gif);
    assert.ok(info.frames > 1, `${name}: tek kare (${info.frames})`);
    assert.ok(info.loops, `${name}: döngü yok`);
    assert.ok(gif.length < 3 * 1024 * 1024, `${name}: ${Math.round(gif.length / 1024)} KB, 3 MB'tan büyük`);
    assert.ok(gif.equals(await make()), `${name}: aynı veri aynı GIF'i vermeli`);
  }
});

test('ascii: dosya adı içerikle eşleşir (GIF → .gif, PNG → .png)', async () => {
  assert.equal(cards.fileName('hosgeldin', await cards.welcome({ name: 'X', avatarUrl: null, server: 'S', count: 1 })), 'hosgeldin.gif');
  assert.equal(cards.fileName('kart', cards.logo(128)), 'kart.png');
  assert.equal(cards.fileName('kart', null), 'kart.png');
});

test('ascii: BRAND_ANIMATED=false ile hoş geldin ve level up statik PNG', () => {
  const { spawnSync } = require('node:child_process');
  const path = require('node:path');
  const script = `
    global.fetch = async () => ({ ok: false });
    const cards = require('./src/utils/cards');
    (async () => {
      const w = await cards.welcome({ name: 'X', avatarUrl: null, server: 'S', count: 1 });
      const l = await cards.levelUp({ name: 'X', avatarUrl: null, level: 2 });
      console.log(JSON.stringify([w.subarray(1, 4).toString(), l.subarray(1, 4).toString()]));
    })();`;
  const out = spawnSync(process.execPath, ['-e', script], { cwd: path.join(__dirname, '..'), env: { ...process.env, BRAND_STYLE: 'ascii', BRAND_ANIMATED: 'false' }, encoding: 'utf8' });
  assert.equal(out.status, 0, out.stderr);
  assert.deepEqual(JSON.parse(out.stdout.trim().split('\n').at(-1)), ['PNG', 'PNG']);
});
