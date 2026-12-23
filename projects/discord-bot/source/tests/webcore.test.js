/** Webcore stili (BRAND_STYLE=webcore): 2000'ler interneti. Stil modül yüklenirken seçildiği için ayrı dosyada denenir. */
process.env.BRAND_STYLE = 'webcore';

const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { createCanvas, loadImage } = require('@napi-rs/canvas');

const cards = require('../src/utils/cards');
const { brand } = require('../src/config');

global.fetch = async () => ({ ok: false });

const isImage = (b) => Buffer.isBuffer(b) && (b.subarray(1, 4).toString() === 'PNG' || b.subarray(0, 4).toString() === 'GIF8');

async function pixels(buf, width = 400) {
  const img = await loadImage(buf);
  const h = Math.round((img.height / img.width) * width);
  const canvas = createCanvas(width, h);
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, width, h);
  return ctx.getImageData(0, 0, width, h).data;
}

/** Belirli bir renge yakın piksel sayısı. */
const near = (data, [r, g, b], tol = 18) => {
  let n = 0;
  for (let i = 0; i < data.length; i += 4) if (Math.abs(data[i] - r) <= tol && Math.abs(data[i + 1] - g) <= tol && Math.abs(data[i + 2] - b) <= tol) n++;
  return n;
};
const FACE = [192, 192, 192];
const NAVY = [0, 0, 128];

const team = (n = 5) => Array.from({ length: n }, (_, i) => ({ name: `Oyuncu ${i}`, avatarUrl: null, elo: 1000 + i * 15, delta: i % 2 ? -16 : 16, role: ['Top', 'Jungle', 'Mid', 'ADC', 'Support'][i] }));

async function sample() {
  return {
    rank: await cards.rank({ name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 }),
    welcome: await cards.welcome({ name: 'Çağrı', avatarUrl: null, server: 'Sunucu', count: 1284 }),
    profile: await cards.profile({ name: 'Yiğit', avatarUrl: null, games: [{ name: 'Valorant', tier: { name: 'Diamond', level: 5 }, elo: 1342, wins: 10, losses: 5, form: ['W', 'L'] }] }),
    leaderboard: await cards.leaderboard({ category: '5v5', title: 'Valorant Leaderboard', rows: team(8).map((p, i) => ({ rank: i + 1, name: p.name, avatarUrl: null, main: '1.234', unit: 'ELO', sub: 'Diamond • 3W 1L' })), page: 1, pages: 2 }),
    result: await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5 • #12', subtitle: 'Ascent', winner: 'A', teams: { A: team(), B: team() } }),
    start: await cards.matchResult({ phase: 'start', category: 'Match Started', title: 'LoL 5v5', teams: { A: team(), B: team() } }),
    levelUp: await cards.levelUp({ name: 'Çağrı', avatarUrl: null, level: 12, reward: 'Active' }),
    wallet: await cards.wallet({ name: 'Yiğit', avatarUrl: null, balance: 12345, position: 2, streak: 3 }),
    companion: await cards.companionCard({ name: 'Luna', style: 'Mesafeli', stage: 'Tanıdık', closeness: 60, from: 25, to: 100, streak: 3, days: 4, messages: 50, hasNotes: true }),
    banner: cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Subtitle', split: true }),
    brandBanner: cards.brandBanner({ name: 'Bot', tagline: 'Slogan • Özel Odalar • Koruma • Sohbet' }),
  };
}

test('webcore stili seçildi', () => {
  assert.equal(brand.style, 'webcore');
});

test('webcore: tüm kartlar gri pencere ve lacivert başlık çubuğuyla çizilir (hoş geldin dahil, ASCII değil)', async () => {
  for (const [name, buf] of Object.entries(await sample())) {
    assert.ok(isImage(buf), `${name}: PNG/GIF değil`);
    const data = await pixels(buf);
    assert.ok(near(data, FACE, 6) > 300, `${name}: gri pencere gövdesi yok`);
    assert.ok(near(data, NAVY, 30) > 100, `${name}: lacivert başlık çubuğu yok`);
  }
});

test('webcore: logo mavi dünya, 512 px', async () => {
  const buf = cards.logo(512);
  const img = await loadImage(buf);
  assert.equal(img.width, 512);
  const data = await pixels(buf, 128);
  let blue = 0;
  for (let i = 0; i < data.length; i += 4) if (data[i + 2] > 150 && data[i + 2] > data[i] * 1.5) blue++;
  assert.ok(blue > 128 * 128 * 0.25, `logonun dörtte biri mavi olmalı (${blue})`);
});

test('webcore: görseller kararlı ve yüksek çözünürlüklü', async () => {
  const input = { name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 };
  const a = await cards.rank(input);
  assert.ok(a.equals(await cards.rank(input)), 'yıldızlar sabit tohumlu olmalı');
  assert.ok((await loadImage(a)).width >= 1200);
});

test('webcore: uç durumlar çökmez', async () => {
  const long = 'Çok Uzun Bir Kullanıcı Adı Ve Daha Da Uzun Soyadı Burada Biter';
  const out = [
    await cards.rank({ name: long, avatarUrl: null, level: 123, xp: 0, need: 0, position: 1234, totalXp: 99999999, messages: 99999999, voiceMin: 99999999 }),
    await cards.welcome({ name: long, avatarUrl: null, server: long.repeat(3), count: 1234567 }),
    await cards.profile({ name: long, avatarUrl: null, games: [] }),
    await cards.leaderboard({ category: '5v5', title: 'Leaderboard', rows: [] }),
    await cards.leaderboard({ category: 'Level', title: long, rows: [{ rank: 1, name: long, avatarUrl: null, main: '123.456.789', unit: 'XP', sub: long }] }),
    await cards.matchResult({ category: 'Match Result', title: long, subtitle: long.repeat(3), winner: 'B', teams: { A: team(2), B: team(3) } }),
    await cards.levelUp({ name: long, avatarUrl: null, level: 1000, reward: long }),
    await cards.levelUp({ name: 'X', avatarUrl: null, level: 2 }),
    await cards.wallet({ name: long, avatarUrl: null, balance: 123456789012, position: 99, streak: 0 }),
    await cards.companionCard({ name: long, style: long, stage: 'Sevgili', closeness: 400, from: 250, to: null, streak: 0, days: 0, messages: 0, hasNotes: false }),
    cards.banner({ category: long, title: long, subtitle: long.repeat(3) }),
    cards.brandBanner({ name: long, tagline: Array.from({ length: 8 }, (_, i) => `Özellik ${i}`).join(' • ') }),
    cards.logo(128),
  ];
  for (const buf of out) assert.ok(isImage(buf));
});

const gifInfo = (b) => ({ frames: b.toString('latin1').split('\x21\xf9\x04').length - 1, loops: b.includes(Buffer.from('NETSCAPE2.0')) });

test('webcore: hoş geldin ve level up animasyonlu GIF; döngülü, 3 MB altında, kararlı', async () => {
  const welcome = () => cards.welcome({ name: 'Çağrı', avatarUrl: null, server: 'Sunucu', count: 1284 });
  const levelUp = () => cards.levelUp({ name: 'Çağrı', avatarUrl: null, level: 12, reward: 'Active' });
  for (const [name, make] of [['welcome', welcome], ['levelUp', levelUp]]) {
    const gif = await make();
    assert.equal(gif.subarray(0, 6).toString(), 'GIF89a', `${name}: GIF değil`);
    const info = gifInfo(gif);
    assert.ok(info.frames > 1 && info.loops, `${name}: ${info.frames} kare, döngü ${info.loops}`);
    assert.ok(gif.length < 3 * 1024 * 1024, `${name}: ${Math.round(gif.length / 1024)} KB`);
    assert.ok(gif.equals(await make()), `${name}: aynı veri aynı GIF'i vermeli`);
    assert.equal(cards.fileName('kart', gif), 'kart.gif');
  }
});

test('webcore: BRAND_ANIMATED=false ile hoş geldin ve level up statik PNG', () => {
  const script = `
    global.fetch = async () => ({ ok: false });
    const cards = require('./src/utils/cards');
    (async () => {
      const w = await cards.welcome({ name: 'X', avatarUrl: null, server: 'S', count: 1 });
      const l = await cards.levelUp({ name: 'X', avatarUrl: null, level: 2 });
      console.log(JSON.stringify([w.subarray(1, 4).toString(), l.subarray(1, 4).toString()]));
    })();`;
  const out = spawnSync(process.execPath, ['-e', script], { cwd: path.join(__dirname, '..'), env: { ...process.env, BRAND_STYLE: 'webcore', BRAND_ANIMATED: 'false' }, encoding: 'utf8' });
  assert.equal(out.status, 0, out.stderr);
  assert.deepEqual(JSON.parse(out.stdout.trim().split('\n').at(-1)), ['PNG', 'PNG']);
});
