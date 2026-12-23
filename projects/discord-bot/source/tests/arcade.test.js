/** Arcade stili (BRAND_STYLE=arcade): gerçek 1-bit piksel görünümü. Ayrı dosya, çünkü stil modül yüklenirken seçilir. */
process.env.BRAND_STYLE = 'arcade';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createCanvas, loadImage } = require('@napi-rs/canvas');

const cards = require('../src/utils/cards');
const { brand } = require('../src/config');

global.fetch = async () => ({ ok: false });

async function pixels(png, width) {
  const img = await loadImage(png);
  const w = width ?? img.width;
  const h = Math.round((img.height / img.width) * w);
  const canvas = createCanvas(w, h);
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, w, h);
  return { data: ctx.getImageData(0, 0, w, h).data, w, h, img };
}

const team = () => Array.from({ length: 5 }, (_, i) => ({ name: `Oyuncu ${i}`, avatarUrl: null, elo: 1000 + i, delta: i % 2 ? -16 : 16, role: 'Top' }));

async function sample() {
  return {
    rank: await cards.rank({ name: 'Yiğit Şahin', avatarUrl: null, level: 12, xp: 1200, need: 2300, position: 3, totalXp: 18000, messages: 1800, voiceMin: 900 }),
    profile: await cards.profile({ name: 'Yiğit', avatarUrl: null, games: [{ name: 'Valorant', tier: { name: 'Diamond', level: 5 }, elo: 1342, wins: 31, losses: 18, form: ['W', 'L', 'W'] }] }),
    leaderboard: await cards.leaderboard({ category: '5v5', title: 'Valorant Leaderboard', rows: team().map((p, i) => ({ rank: i + 1, name: p.name, avatarUrl: null, main: '1.234', unit: 'ELO', sub: 'Diamond 3W 1L' })), page: 1, pages: 2 }),
    result: await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5 • #12', subtitle: 'Ascent • Attack: Team A Defense: Team B', winner: 'A', teams: { A: team(), B: team() } }),
    banner: cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Alt başlık', split: true }),
    logo: cards.logo(512),
    brandBanner: cards.brandBanner({ name: 'Lobi', tagline: '5v5 • Özel Odalar • Koruma • Sohbet' }),
  };
}

test('arcade stili seçildi', () => {
  assert.equal(brand.style, 'arcade');
});

test('arcade: gerçek 1-bit (yalnızca saf siyah ve beyaz piksel), 4 katı büyütülmüş', async () => {
  for (const [name, png] of Object.entries(await sample())) {
    const { data, img } = await pixels(png);
    assert.equal(img.width % 4, 0, `${name}: genişlik 4'ün katı olmalı (piksel ızgarası)`);
    const colors = new Set();
    for (let i = 0; i < data.length; i += 4) colors.add((data[i] << 16) | (data[i + 1] << 8) | data[i + 2]);
    assert.ok([...colors].every((c) => c === 0x000000 || c === 0xffffff), `${name}: siyah/beyaz dışında renk var`);
  }
});

test('arcade: gerçek avatar noktalanır (tam siyah/beyaz bloklar değil, karışık desen)', async () => {
  const src = createCanvas(64, 64);
  const sctx = src.getContext('2d');
  const grad = sctx.createLinearGradient(0, 0, 64, 0);
  grad.addColorStop(0, '#000');
  grad.addColorStop(1, '#fff');
  sctx.fillStyle = grad;
  sctx.fillRect(0, 0, 64, 64);
  const gradientPng = src.toBuffer('image/png');
  global.fetch = async () => ({ ok: true, arrayBuffer: async () => gradientPng });
  const png = await cards.rank({ name: 'X', avatarUrl: 'https://example.com/gradient-avatar.png', level: 1, xp: 1, need: 10, position: 1, totalXp: 1, messages: 1, voiceMin: 1 });
  const { data, w } = await pixels(png);
  let white = 0;
  let total = 0;
  for (let y = 80; y < 240; y += 4) {
    for (let x = 44; x < 204; x += 4) {
      total++;
      if (data[(y * w + x) * 4] > 128) white++;
    }
  }
  const ratio = white / total;
  assert.ok(ratio > 0.25 && ratio < 0.75, `gradyan avatar noktalanmalı (beyaz oranı ${ratio.toFixed(2)})`);
});
