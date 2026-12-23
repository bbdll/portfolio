/** Western stili (BRAND_STYLE=western): portreler yüksek kontrastlı siyah-beyaz fotoğraf, her şey renksiz. */
process.env.BRAND_STYLE = 'western';

const test = require('node:test');
const assert = require('node:assert/strict');
const { createCanvas, loadImage } = require('@napi-rs/canvas');

const cards = require('../src/utils/cards');
const { brand } = require('../src/config');

async function pixels(png, width) {
  const img = await loadImage(png);
  const w = width ?? img.width;
  const h = Math.round((img.height / img.width) * w);
  const canvas = createCanvas(w, h);
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, w, h);
  return ctx.getImageData(0, 0, w, h).data;
}

test('western stili seçildi', () => {
  assert.equal(brand.style, 'western');
});

test('western: renkli profil fotoğrafı bile siyah-beyaz ve çok tonlu çıkar; kartlar renksiz', async () => {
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
    const png = await cards.wallet({ name: 'X', avatarUrl: 'https://example.com/colour-avatar.png', balance: 1, position: 1, streak: 0 });
    const data = await pixels(png, 760);
    const levels = new Set();
    let colorful = 0;
    for (let i = 0; i < data.length; i += 4) {
      levels.add(data[i] >> 3);
      const max = Math.max(data[i], data[i + 1], data[i + 2]);
      const min = Math.min(data[i], data[i + 1], data[i + 2]);
      if (data[i + 3] >= 200 && max > 0 && (max - min) / max >= 0.3 && max / 255 >= 0.22) colorful++;
    }
    assert.equal(colorful, 0, 'renkli fotoğraf siyah-beyaza çevrilmeli');
    assert.ok(levels.size > 12, `portre çok tonlu gri olmalı (${levels.size} ton)`);
  } finally {
    global.fetch = previous;
  }
});

test('western: tüm kartlar üretilir', async () => {
  global.fetch = async () => ({ ok: false });
  // Hoş geldin ve level up kartları animasyonlu GIF olabilir (BRAND_ANIMATED); ikisi de geçerli görsel.
  const isPng = (b) => Buffer.isBuffer(b) && (b.subarray(1, 4).toString() === 'PNG' || b.subarray(0, 4).toString() === 'GIF8');
  const team = Array.from({ length: 5 }, (_, i) => ({ name: `Oyuncu ${i}`, avatarUrl: null, elo: 1000 + i, delta: 16, role: 'Top' }));
  assert.ok(isPng(await cards.rank({ name: 'Çağrı', avatarUrl: null, level: 3, xp: 1, need: 9, position: 1, totalXp: 5, messages: 1, voiceMin: 1 })));
  assert.ok(isPng(await cards.profile({ name: 'Yiğit', avatarUrl: null, games: [] })));
  assert.ok(isPng(await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5', winner: 'A', teams: { A: team, B: team } })));
  assert.ok(isPng(cards.logo(512)));
  assert.ok(isPng(cards.banner({ category: '5v5', title: 'Match Center', split: true })));
});
