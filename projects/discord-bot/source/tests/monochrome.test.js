/**
 * Görsel kural (siyah-beyaz stiller): tam siyah zemin üzerinde siyah-beyaz (renksiz). Piksel analiziyle doğrulanır; yeni bir kart
 * yanlışlıkla renk ya da gri zemin eklerse bu test kırılır. BRAND_COLOR / BRAND_BG / EMBED_COLOR ayarları da denenir.
 * Varsayılan `ascii` stili bilerek renkli (bkz. ascii.test.js); bu dosya siyah-beyaz `minimal` stiliyle çalışır. Hoş geldin kartı her
 * stilde ortak ve renkli ASCII olduğu için renksizlik kontrolüne girmez.
 */
process.env.BRAND_STYLE ??= 'minimal';
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { createCanvas, loadImage } = require('@napi-rs/canvas');

const cards = require('../src/utils/cards');
const ui = require('../src/utils/ui');
const { brand, colors } = require('../src/config');

global.fetch = async () => ({ ok: false });

async function pixels(png, width = 300) {
  const img = await loadImage(png);
  const h = Math.round((img.height / img.width) * width);
  const canvas = createCanvas(width, h);
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, width, h);
  return { data: ctx.getImageData(0, 0, width, h).data, w: width, h };
}

/** Doygun (renkli) ve parlak piksellerin sayısı. */
async function colorfulPixels(png) {
  const { data } = await pixels(png);
  let n = 0;
  for (let i = 0; i < data.length; i += 4) {
    if (data[i + 3] < 200) continue;
    const max = Math.max(data[i], data[i + 1], data[i + 2]);
    const min = Math.min(data[i], data[i + 1], data[i + 2]);
    if (max > 0 && (max - min) / max >= 0.3 && max / 255 >= 0.22) n++;
  }
  return n;
}

/** Neredeyse siyah (parlaklık < 24) piksellerin oranı: zemin siyahsa görselin büyük kısmı siyah olmalı. */
async function darkRatio(png) {
  const { data } = await pixels(png);
  let dark = 0;
  for (let i = 0; i < data.length; i += 4) {
    if (data[i] * 0.3 + data[i + 1] * 0.59 + data[i + 2] * 0.11 < 24) dark++;
  }
  return dark / (data.length / 4);
}

const team = (n = 5) => Array.from({ length: n }, (_, i) => ({ name: `Oyuncu ${i}`, avatarUrl: null, elo: 1000 + i * 15, delta: i % 2 ? -16 : 16, role: ['Top', 'Jungle', 'Mid', 'ADC', 'Support'][i] }));
const tiers = [
  { name: 'Bronze', color: 0xcd7f32, level: 1 },
  { name: 'Diamond', color: 0x4f8cff, level: 5 },
  { name: 'Legend', color: 0xff5a5f, level: 6 },
];

async function allCards() {
  return {
    rank: await cards.rank({ name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 }),
    profile: await cards.profile({
      name: 'Yiğit',
      avatarUrl: null,
      games: tiers.map((tier, i) => ({ name: ['Valorant', 'LoL', 'General'][i], tier, elo: 1000 + i * 200, wins: 10 + i, losses: 5, form: ['W', 'L', 'W', 'W', 'L'] })),
    }),
    leaderboard: await cards.leaderboard({ category: '5v5', title: 'Leaderboard', rows: team(5).map((p, i) => ({ rank: i + 1, name: p.name, avatarUrl: null, main: '1.234', unit: 'ELO', sub: 'Diamond • 3W 1L' })), page: 1, pages: 2 }),
    result: await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5', subtitle: 'Ascent', winner: 'A', teams: { A: team(), B: team() } }),
    start: await cards.matchResult({ phase: 'start', category: 'Match Started', title: 'LoL 5v5', teams: { A: team(), B: team() } }),
    banner: cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Subtitle', split: true }),
    bannerPlain: cards.banner({ category: 'Destek', title: 'Destek Talebi', locale: 'tr-TR' }),
    logo: cards.logo(512),
    brandBanner: cards.brandBanner({ name: 'Bot', tagline: 'Slogan' }),
    levelUp: await cards.levelUp({ name: 'Çağrı', avatarUrl: null, level: 12, reward: 'Active' }),
    wallet: await cards.wallet({ name: 'Yiğit', avatarUrl: null, balance: 12345, position: 2, streak: 3 }),
    companion: await cards.companionCard({ name: 'Luna', style: 'Mesafeli ve flörtöz', stage: 'Tanıdık', closeness: 60, from: 25, to: 100, streak: 3, days: 4, messages: 50, hasNotes: true }),
  };
}

test('siyah-beyaz stil: tüm görseller renksiz (yalnızca siyah, beyaz ve gri)', async () => {
  assert.equal(brand.color, '#ffffff');
  assert.equal(brand.background, '#000000');
  for (const [name, png] of Object.entries(await allCards())) {
    const colorful = await colorfulPixels(png);
    assert.equal(colorful, 0, `${name}: renkli piksel var (${colorful}); görseller siyah-beyaz olmalı`);
  }
});

test('tüm görsellerin zemini tam siyah (görselin büyük kısmı saf siyah)', async () => {
  for (const [name, png] of Object.entries(await allCards())) {
    const ratio = await darkRatio(png);
    assert.ok(ratio > 0.5, `${name}: zemin siyah değil (siyah piksel oranı ${ratio.toFixed(2)})`);
  }
});

test('embed yan şeridi tam siyah (durum renkleri yok)', () => {
  const black = 0x010101; // Discord 0 değerini "renk yok" sayıp gri şerit çizdiği için 0 yerine 0x010101
  for (const key of Object.keys(colors)) assert.equal(colors[key], black, `colors.${key} siyah olmalı`);
  for (const embed of [ui.ok('x'), ui.fail('x'), ui.warn('x'), ui.info('x'), ui.panel({ description: 'x' })]) {
    assert.equal(embed.toJSON().color, black);
  }
});

const run = (script, env) => {
  const out = spawnSync(process.execPath, ['-e', script], { cwd: path.join(__dirname, '..'), env: { ...process.env, ...env }, encoding: 'utf8' });
  assert.equal(out.status, 0, out.stderr);
  return JSON.parse(out.stdout.trim().split('\n').at(-1));
};

test('BRAND_COLOR ile vurgu rengi değişince tüm görseller o renge döner; geçersiz değer beyaza düşer', () => {
  const script = `
    const { createCanvas, loadImage } = require('@napi-rs/canvas');
    const cards = require('./src/utils/cards');
    (async () => {
      const pngs = [cards.logo(256), cards.banner({ category: 'A', title: 'B' }), await cards.wallet({ name: 'X', avatarUrl: null, balance: 5, position: 1, streak: 0 })];
      const result = [];
      for (const png of pngs) {
        const img = await loadImage(png);
        const c = createCanvas(120, Math.round(img.height / img.width * 120));
        const ctx = c.getContext('2d');
        ctx.drawImage(img, 0, 0, c.width, c.height);
        const { data } = ctx.getImageData(0, 0, c.width, c.height);
        const bins = new Array(36).fill(0);
        let colorful = 0;
        for (let i = 0; i < data.length; i += 4) {
          const [r, g, b] = [data[i], data[i + 1], data[i + 2]];
          const max = Math.max(r, g, b), min = Math.min(r, g, b), d = max - min;
          if (data[i + 3] < 200 || max === 0 || d / max < 0.3 || max / 255 < 0.22) continue;
          colorful++;
          let h = max === r ? ((g - b) / d) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
          bins[Math.floor(((h * 60 + 360) % 360) / 10)]++;
        }
        result.push({ colorful, hue: bins.indexOf(Math.max(...bins)) * 10 + 5 });
      }
      console.log(JSON.stringify(result));
    })();`;
  // Mavi (#4f8cff, ton ~218)
  for (const { colorful, hue } of run(script, { BRAND_COLOR: '#4f8cff' })) {
    assert.ok(colorful > 0, 'mavi vurgu görünmeli');
    assert.ok(hue >= 200 && hue <= 235, `baskın ton maviye dönmedi: ${hue}`);
  }
  // Geçersiz değer -> varsayılan beyaz (renksiz)
  for (const { colorful } of run(script, { BRAND_COLOR: 'mavi' })) assert.equal(colorful, 0);
});

test('BRAND_BG ile zemin rengi, EMBED_COLOR ile embed şeridi değiştirilebilir', () => {
  const embeds = run(
    `const { colors } = require('./src/config'); console.log(JSON.stringify([colors.main, colors.success, colors.error]));`,
    { EMBED_COLOR: 'auto' },
  );
  assert.equal(embeds[1], 0x3ba55d, 'auto: durum renkleri geri gelir');
  assert.equal(embeds[2], 0xed4245);
  const custom = run(`const { colors } = require('./src/config'); console.log(JSON.stringify([colors.success]));`, { EMBED_COLOR: '#123456' });
  assert.equal(custom[0], 0x123456);
  const bg = run(
    `const { brand } = require('./src/config'); console.log(JSON.stringify([brand.background]));`,
    { BRAND_BG: '#101010' },
  );
  assert.equal(bg[0], '#101010');
});

test('BRAND_STYLE ile sekiz stil de çalışır (soft, flat, arcade, western, eboy, minimal, ascii, webcore)', () => {
  for (const style of ['soft', 'flat', 'arcade', 'western', 'eboy', 'minimal', 'ascii', 'webcore']) {
    const out = run(
      `const cards = require('./src/utils/cards');
       (async () => {
         const png = await cards.rank({ name: 'Yiğit', avatarUrl: null, level: 3, xp: 10, need: 100, position: 1, totalXp: 50, messages: 5, voiceMin: 1 });
         const wide = await cards.leaderboard({ category: '5v5', title: 'Leaderboard', rows: [{ rank: 1, name: 'A', avatarUrl: null, main: '1', unit: 'ELO' }] });
         console.log(JSON.stringify({ png: png.subarray(1, 4).toString(), wide: wide.subarray(1, 4).toString(), soft: typeof cards.soft.rank }));
       })();`,
      { BRAND_STYLE: style },
    );
    assert.equal(out.png, 'PNG', style);
    assert.equal(out.wide, 'PNG', style);
    assert.equal(out.soft, 'function');
  }
  // Geçersiz stil adı varsayılana (ascii) düşer
  assert.equal(run(`const { brand } = require('./src/config'); console.log(JSON.stringify({ style: brand.style }));`, { BRAND_STYLE: 'saçma' }).style, 'ascii');
});
