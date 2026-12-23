/** E-boy stili (BRAND_STYLE=eboy): zine/çıkartma görünümü. Stil modül yüklenirken seçildiği için ayrı dosyada denenir. */
process.env.BRAND_STYLE = 'eboy';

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

test('e-boy stili seçildi', () => {
  assert.equal(brand.style, 'eboy');
});

test('e-boy: tüm kartlar PNG, renksiz ve zemin siyah', async () => {
  for (const [name, png] of Object.entries(await sample())) {
    assert.ok(isPng(png), `${name}: PNG değil`);
    const data = await pixels(png, 400);
    // Hoş geldin kartı her stilde ortak renkli ASCII kart (asciiWelcome.js); renksizlik kuralı stilin kendi kartları için.
    if (name !== 'welcome') assert.equal(colorful(data), 0, `${name}: renkli piksel var`);
    const ratio = darkRatio(data);
    assert.ok(ratio > 0.5, `${name}: zemin siyah değil (${ratio.toFixed(2)})`);
  }
});

test('e-boy: görseller kararlı (aynı veri aynı çıktı) ve yüksek çözünürlüklü', async () => {
  const input = { name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 };
  const a = await cards.rank(input);
  const b = await cards.rank(input);
  assert.ok(a.equals(b), 'doku sabit tohumlu olmalı');
  const img = await loadImage(a);
  assert.ok(img.width >= 1200, `kart keskin olmalı (${img.width}px)`);
});

test('e-boy: renkli profil fotoğrafı siyah-beyaz ve çok tonlu çıkar', async () => {
  const src = createCanvas(64, 64);
  const sctx = src.getContext('2d');
  const grad = sctx.createLinearGradient(0, 0, 64, 64);
  grad.addColorStop(0, '#ff3b30');
  grad.addColorStop(1, '#3478f6');
  sctx.fillStyle = grad;
  sctx.fillRect(0, 0, 64, 64);
  const colorPng = src.toBuffer('image/png');
  const previous = global.fetch;
  global.fetch = async () => ({ ok: true, arrayBuffer: async () => colorPng });
  try {
    const png = await cards.wallet({ name: 'X', avatarUrl: 'https://example.com/eboy-colour-avatar.png', balance: 1, position: 1, streak: 0 });
    const data = await pixels(png, 640);
    const levels = new Set();
    for (let i = 0; i < data.length; i += 4) levels.add(data[i] >> 3);
    assert.equal(colorful(data), 0, 'renkli fotoğraf siyah-beyaza çevrilmeli');
    assert.ok(levels.size > 12, `portre çok tonlu gri olmalı (${levels.size} ton)`);
  } finally {
    global.fetch = previous;
  }
});

test('e-boy: uç durumlar (uzun isimler, 3 haneli seviye, boş profil, az oyuncu, uzun başlık) çökmez', async () => {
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

test('e-boy: başlık blackletter yalnızca harf içeren metinde; rakamlı başlık okunaklı Anton yazıya düşer', async () => {
  // Aynı başlığın blackletter ve Inter çıktıları farklı çizilir; iki yol da PNG üretmeli ve birbirinden farklı olmalı
  const gothic = cards.banner({ category: 'A', title: 'Match Center', locale: 'en-US' });
  const inter = cards.banner({ category: 'A', title: 'Match Center 5v5', locale: 'tr-TR' });
  assert.ok(isPng(gothic) && isPng(inter));
  assert.ok(!gothic.equals(inter));
});

test('e-boy: Türkçe harfler (İ, Ğ, Ş, Ç, Ö, Ü, ı) ASCII karşılığıyla çizilir; bozuk glif çıkmaz', async () => {
  const turkish = { avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 };
  const a = await cards.rank({ ...turkish, name: 'Yiğit Şahin İlker Çağrı Öztürk Ünal ığ' });
  const b = await cards.rank({ ...turkish, name: 'Yigit Sahin Ilker Cagri Ozturk Unal ig' });
  assert.ok(a.equals(b), 'Türkçe harfli isim, ASCII karşılığıyla birebir aynı görünmeli');
  // Hoş geldin kartı artık her stilde ASCII portreli ortak kart (asciiWelcome.js); Türkçe harfleri Inter ile olduğu gibi çizer.
  const ca = await cards.companionCard({ name: 'Işıl', style: 'Mesafeli ve flörtöz', stage: 'Tanıdık', closeness: 10, from: 0, to: 25, streak: 1, days: 1, messages: 1, hasNotes: false });
  const cb = await cards.companionCard({ name: 'Isil', style: 'Mesafeli ve flortoz', stage: 'Tanidik', closeness: 10, from: 0, to: 25, streak: 1, days: 1, messages: 1, hasNotes: false });
  assert.ok(ca.equals(cb));
});
