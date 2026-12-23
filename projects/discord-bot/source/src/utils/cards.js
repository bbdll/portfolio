/**
 * Görsel kartlar (rank, profil, hoş geldin). @napi-rs/canvas ile çizilir, Inter fontu projeye gömülüdür.
 * Canvas yüklenemezse (ör. desteklenmeyen platform) fonksiyonlar null döner; çağıranlar embed'e düşer.
 */
const path = require('node:path');
const { brand } = require('../config');

let canvasLib = null;
try {
  canvasLib = require('@napi-rs/canvas');
  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-Regular.ttf'), 'Inter');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-SemiBold.ttf'), 'Inter SemiBold');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-ExtraBold.ttf'), 'Inter ExtraBold');
} catch (err) {
  console.warn('[kart] canvas yüklenemedi, görsel kartlar kapalı:', err.message);
}

const available = () => canvasLib !== null;

// Discord görselleri küçülterek gösterir; 2x çizim, özellikle yüksek DPI ekranlarda keskin görünmesini sağlar.
const SCALE = 2;

function make(w, h) {
  const canvas = canvasLib.createCanvas(w * SCALE, h * SCALE);
  const ctx = canvas.getContext('2d');
  ctx.scale(SCALE, SCALE);
  return { canvas, ctx };
}

// Tek renk ilkesi: görsellerde yalnızca bu vurgu rengi ve nötr griler kullanılır.
const ACCENT = brand.color;
const BG = brand.background;
const NEUTRAL_B = '#cbd0d8'; // ikinci taraf (takım B) için nötr açık gri

const C = {
  bgTop: BG,
  bgBottom: shade(BG, 0.02),
  ink: BG, // vurgu rengi üzerindeki koyu metin
  panel: 'rgba(255,255,255,0.04)',
  line: 'rgba(255,255,255,0.11)',
  text: '#f2f3f5',
  muted: '#9aa0ab',
  gold: ACCENT,
  goldLight: shade(ACCENT, 0.55),
  win: ACCENT,
  loss: '#6b7280',
};

/** #rrggbb rengine 0-1 arası saydamlık ekler. */
const withAlpha = (color, a) => `${color}${Math.round(a * 255).toString(16).padStart(2, '0')}`;

const font = (weight, size) => `${size}px "${weight === 'xbold' ? 'Inter ExtraBold' : weight === 'semi' ? 'Inter SemiBold' : 'Inter'}"`;
const fmt = (n) => Number(n).toLocaleString('tr-TR');

function roundRect(ctx, x, y, w, h, r) {
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, r);
}

function hexagon(ctx, cx, cy, r) {
  ctx.beginPath();
  for (let i = 0; i < 6; i++) {
    const a = (Math.PI / 3) * i - Math.PI / 2;
    const x = cx + r * Math.cos(a);
    const y = cy + r * Math.sin(a);
    if (i === 0) ctx.moveTo(x, y);
    else ctx.lineTo(x, y);
  }
  ctx.closePath();
}

const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];

/** #rrggbb rengini oranla açar (amount > 0) ya da koyulaştırır (amount < 0). */
function shade(color, amount) {
  const n = parseInt(color.slice(1), 16);
  const ch = (shift) => {
    const v = (n >> shift) & 255;
    return Math.max(0, Math.min(255, Math.round(amount >= 0 ? v + (255 - v) * amount : v * (1 + amount))));
  };
  return `#${((ch(16) << 16) | (ch(8) << 8) | ch(0)).toString(16).padStart(6, '0')}`;
}

/** Metni verilen genişliğe sığdırır (gerekirse küçültüp sonra "…" ile keser). */
function fitText(ctx, text, weight, size, maxWidth, minSize = 18) {
  let s = size;
  ctx.font = font(weight, s);
  while (ctx.measureText(text).width > maxWidth && s > minSize) {
    s -= 2;
    ctx.font = font(weight, s);
  }
  if (ctx.measureText(text).width <= maxWidth) return text;
  let t = text;
  while (t.length > 1 && ctx.measureText(`${t}…`).width > maxWidth) t = t.slice(0, -1);
  return `${t}…`;
}

const avatarCache = new Map(); // url -> { img, at }
const AVATAR_TTL_MS = 10 * 60 * 1000;

async function loadAvatar(url) {
  if (!url) return null;
  const hit = avatarCache.get(url);
  if (hit && Date.now() - hit.at < AVATAR_TTL_MS) return hit.img;
  try {
    const res = await fetch(url, { signal: AbortSignal.timeout(5000) });
    if (!res.ok) return null;
    const img = await canvasLib.loadImage(Buffer.from(await res.arrayBuffer()));
    if (avatarCache.size > 300) avatarCache.delete(avatarCache.keys().next().value);
    avatarCache.set(url, { img, at: Date.now() });
    return img;
  } catch {
    return null;
  }
}

/** Küçük, halkasız yuvarlak avatar (liste satırları için). */
function smallAvatar(ctx, img, name, cx, cy, size) {
  const r = size / 2;
  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.clip();
  if (img) ctx.drawImage(img, cx - r, cy - r, size, size);
  else {
    ctx.fillStyle = '#171717';
    ctx.fillRect(cx - r, cy - r, size, size);
    ctx.fillStyle = C.muted;
    ctx.font = font('xbold', size * 0.45);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText((name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), cx, cy + 1);
  }
  ctx.restore();
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.strokeStyle = 'rgba(255,255,255,0.14)';
  ctx.lineWidth = 2;
  ctx.stroke();
}

function background(ctx, w, h, accent = C.gold) {
  const bg = ctx.createLinearGradient(0, 0, 0, h);
  bg.addColorStop(0, C.bgTop);
  bg.addColorStop(1, C.bgBottom);
  roundRect(ctx, 0, 0, w, h, 28);
  ctx.fillStyle = bg;
  ctx.fill();
  ctx.save();
  roundRect(ctx, 0, 0, w, h, 28);
  ctx.clip();

  // Köşede yumuşak vurgu ışığı
  const glow = ctx.createRadialGradient(w * 0.92, -h * 0.1, 10, w * 0.92, -h * 0.1, w * 0.62);
  glow.addColorStop(0, withAlpha(accent, 0.06));
  glow.addColorStop(1, withAlpha(accent, 0));
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, w, h);

  // İnce nokta deseni
  ctx.fillStyle = 'rgba(255,255,255,0.028)';
  for (let x = 24; x < w; x += 28) for (let y = 24; y < h; y += 28) ctx.fillRect(x, y, 2, 2);
  ctx.restore();

  roundRect(ctx, 1, 1, w - 2, h - 2, 27);
  ctx.strokeStyle = C.line;
  ctx.lineWidth = 2;
  ctx.stroke();
}

/** Yuvarlak avatar + gradyan halka. Avatar yoksa baş harfli yer tutucu çizer. */
function drawAvatar(ctx, img, name, cx, cy, size, ring = C.gold, tint = false) {
  const r = size / 2;
  const grad = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
  grad.addColorStop(0, shade(ring, 0.45));
  grad.addColorStop(1, shade(ring, -0.25));
  ctx.beginPath();
  ctx.arc(cx, cy, r + 7, 0, Math.PI * 2);
  ctx.fillStyle = grad;
  ctx.fill();
  ctx.beginPath();
  ctx.arc(cx, cy, r + 2, 0, Math.PI * 2);
  ctx.fillStyle = C.bgTop;
  ctx.fill();

  ctx.save();
  ctx.beginPath();
  ctx.arc(cx, cy, r - 2, 0, Math.PI * 2);
  ctx.clip();
  if (img) {
    ctx.drawImage(img, cx - r + 2, cy - r + 2, size - 4, size - 4);
  } else {
    if (tint) {
      const g = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
      g.addColorStop(0, shade(ACCENT, -0.55));
      g.addColorStop(1, shade(ACCENT, -0.82));
      ctx.fillStyle = g;
    } else ctx.fillStyle = '#171717';
    ctx.fillRect(cx - r, cy - r, size, size);
    ctx.fillStyle = tint ? C.goldLight : C.muted;
    ctx.font = font('xbold', size * 0.42);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText((name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), cx, cy + 2);
  }
  ctx.restore();
}

function progressBar(ctx, x, y, w, h, ratio, accent = C.gold) {
  roundRect(ctx, x, y, w, h, h / 2);
  ctx.fillStyle = 'rgba(255,255,255,0.08)';
  ctx.fill();
  const fillW = Math.max(h, w * Math.max(0, Math.min(1, ratio)));
  const grad = ctx.createLinearGradient(x, 0, x + w, 0);
  grad.addColorStop(0, shade(accent, -0.15));
  grad.addColorStop(1, shade(accent, 0.35));
  roundRect(ctx, x, y, fillW, h, h / 2);
  ctx.fillStyle = grad;
  ctx.fill();
}

function label(ctx, text, x, y, { align = 'left', color = C.muted, size = 15, spacing = 2.5, locale = 'en-US' } = {}) {
  ctx.textAlign = align;
  ctx.textBaseline = 'alphabetic';
  ctx.fillStyle = color;
  ctx.font = font('semi', size);
  ctx.letterSpacing = `${spacing}px`;
  const upper = text.toLocaleUpperCase(locale);
  const width = ctx.measureText(upper).width;
  ctx.fillText(upper, x, y);
  ctx.letterSpacing = '0px';
  return width;
}

function text(ctx, value, x, y, { weight = 'xbold', size = 32, color = C.text, align = 'left' } = {}) {
  ctx.textAlign = align;
  ctx.textBaseline = 'alphabetic';
  ctx.fillStyle = color;
  ctx.font = font(weight, size);
  ctx.fillText(value, x, y);
  return ctx.measureText(value).width;
}

/* ------------------------------------------------------------------ */

/** Seviye kartı. */
async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
  if (!available()) return null;
  const W = 934;
  const H = 300;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);

  drawAvatar(ctx, await loadAvatar(avatarUrl), name, 130, 150, 168);

  const left = 258;
  ctx.textBaseline = 'alphabetic';
  label(ctx, 'Level card', left, 78, { color: C.gold });
  text(ctx, fitText(ctx, name, 'xbold', 44, 400), left, 126, { size: 44 });
  // fitText ctx.font'u ayarlar; metni aynı fontla çiz
  ctx.fillStyle = C.text;

  // Sağ üst: seviye ve sıra
  const right = W - 56;
  label(ctx, 'Rank', right - 150, 84, { align: 'right' });
  text(ctx, `#${position}`, right - 150, 128, { size: 44, align: 'right' });
  label(ctx, 'Level', right, 84, { align: 'right' });
  text(ctx, String(level), right, 128, { size: 44, align: 'right', color: C.goldLight });

  // XP çubuğu
  const barX = left;
  const barW = right - left;
  progressBar(ctx, barX, 168, barW, 30, xp / need);
  text(ctx, `${fmt(xp)}`, barX, 232, { weight: 'semi', size: 22 });
  const xpWidth = ctx.measureText(`${fmt(xp)}`).width;
  text(ctx, ` / ${fmt(need)} XP`, barX + xpWidth, 232, { weight: 'regular', size: 22, color: C.muted });
  text(ctx, `%${Math.round((xp / need) * 100)}`, right, 232, { weight: 'semi', size: 22, align: 'right', color: C.goldLight });

  // Alt istatistikler
  const stats = [
    ['Total XP', fmt(totalXp)],
    ['Messages', fmt(messages)],
    ['Voice', `${fmt(voiceMin)} min`],
  ];
  let x = left;
  for (const [k, v] of stats) {
    const kw = label(ctx, k, x, 268, { size: 12, spacing: 2 });
    const vw = text(ctx, v, x + kw + 12, 269, { weight: 'semi', size: 17 });
    x += kw + vw + 52;
  }
  return canvas.toBuffer('image/png');
}

/** Hoş geldin kartı. */
async function welcome({ name, avatarUrl, server, count }) {
  if (!available()) return null;
  const W = 1000;
  const H = 360;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);

  // Sağda zarif çapraz çizgiler
  ctx.save();
  roundRect(ctx, 0, 0, W, H, 28);
  ctx.clip();
  ctx.strokeStyle = withAlpha(ACCENT, 0.1);
  ctx.lineWidth = 2;
  for (let i = 0; i < 9; i++) {
    ctx.beginPath();
    ctx.moveTo(W - 340 + i * 38, H + 20);
    ctx.lineTo(W - 120 + i * 38, -20);
    ctx.stroke();
  }
  ctx.restore();

  drawAvatar(ctx, await loadAvatar(avatarUrl), name, 170, 180, 200);

  const left = 320;
  label(ctx, 'Hoş geldin', left, 138, { color: C.gold, size: 18, spacing: 5, locale: 'tr-TR' });
  text(ctx, fitText(ctx, name, 'xbold', 60, W - left - 60, 30), left, 204, { size: 60 });
  ctx.fillStyle = C.text;
  const lineY = 238;
  roundRect(ctx, left, lineY, 64, 4, 2);
  ctx.fillStyle = C.gold;
  ctx.fill();
  text(ctx, fitText(ctx, server, 'semi', 26, W - left - 60, 18), left, 286, { weight: 'semi', size: 26, color: C.muted });
  text(ctx, `Üye #${fmt(count)}`, left, 322, { weight: 'regular', size: 20, color: C.muted });
  return canvas.toBuffer('image/png');
}

/** 5v5 profil kartı. games: [{ name, tier: { name, color }, elo, wins, losses, form: ['G','M'...] }] */
async function profile({ name, avatarUrl, games }) {
  if (!available()) return null;
  const W = 1000;
  const cols = Math.max(1, Math.min(3, games.length));
  const panelH = 300;
  const H = games.length ? 168 + panelH + 36 : 220;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);

  drawAvatar(ctx, await loadAvatar(avatarUrl), name, 106, 90, 96);
  label(ctx, '5v5 profile', 184, 66, { color: C.gold });
  text(ctx, fitText(ctx, name, 'xbold', 38, W - 184 - 60), 184, 108, { size: 38 });
  ctx.fillStyle = C.text;

  if (!games.length) {
    text(ctx, 'No matches played yet.', 184, 150, { weight: 'regular', size: 20, color: C.muted });
    return canvas.toBuffer('image/png');
  }

  const gap = 20;
  const panelW = (W - 56 * 2 - gap * (cols - 1)) / cols;
  games.slice(0, 3).forEach((game, i) => {
    const px = 56 + i * (panelW + gap);
    const py = 168;

    roundRect(ctx, px, py, panelW, panelH, 22);
    ctx.fillStyle = C.panel;
    ctx.fill();
    ctx.strokeStyle = C.line;
    ctx.lineWidth = 1.5;
    ctx.stroke();

    // Kademe rozeti
    const bx = px + 52;
    const by = py + 62;
    hexagon(ctx, bx, by, 34);
    const g = ctx.createLinearGradient(bx - 34, by - 34, bx + 34, by + 34);
    g.addColorStop(0, shade(ACCENT, 0.3));
    g.addColorStop(1, shade(ACCENT, -0.35));
    ctx.fillStyle = g;
    ctx.fill();
    hexagon(ctx, bx, by, 34);
    ctx.strokeStyle = 'rgba(255,255,255,0.35)';
    ctx.lineWidth = 2;
    ctx.stroke();
    text(ctx, game.tier.label ? String(game.tier.level) : ROMAN[game.tier.level - 1] ?? game.tier.name[0], bx, by + 10, { size: 28, align: 'center', color: C.ink });

    label(ctx, game.name, px + 104, py + 46, { size: 13 });
    text(ctx, game.tier.label ?? game.tier.name, px + 104, py + 80, { size: 26, color: C.text });

    text(ctx, fmt(game.elo), px + 28, py + 150, { size: 46, color: C.goldLight });
    label(ctx, 'ELO', px + 28 + ctx.measureText(fmt(game.elo)).width + 12, py + 150, { size: 13 });

    const total = game.wins + game.losses;
    const rate = total ? game.wins / total : 0;
    text(ctx, `${game.wins}W  ${game.losses}L`, px + 28, py + 190, { weight: 'semi', size: 20 });
    text(ctx, `${Math.round(rate * 100)}%`, px + panelW - 28, py + 190, { weight: 'semi', size: 20, align: 'right', color: C.goldLight });
    progressBar(ctx, px + 28, py + 206, panelW - 56, 12, rate, ACCENT);

    // Son maçlar
    label(ctx, 'Form', px + 28, py + 252, { size: 12, spacing: 2 });
    const dots = game.form.slice(-5);
    dots.forEach((raw, di) => {
      const r = raw === 'G' ? 'W' : raw === 'M' ? 'L' : raw; // eski Türkçe harfler de W/L olarak gösterilir
      const dx = px + panelW - 28 - (dots.length - 1 - di) * 27 - 10;
      ctx.beginPath();
      ctx.arc(dx, py + 247, 10, 0, Math.PI * 2);
      if (r === 'W') {
        ctx.fillStyle = C.win;
        ctx.fill();
        text(ctx, r, dx, py + 252, { size: 12, align: 'center', color: C.ink });
      } else {
        // Mağlubiyet: içi boş gri halka (renk yerine biçimle ayrışır)
        ctx.strokeStyle = C.loss;
        ctx.lineWidth = 2;
        ctx.stroke();
        text(ctx, r, dx, py + 252, { size: 12, align: 'center', color: C.loss });
      }
    });
    if (!dots.length) text(ctx, '—', px + panelW - 28, py + 252, { weight: 'regular', size: 16, align: 'right', color: C.muted });
  });
  return canvas.toBuffer('image/png');
}

const MEDALS = [ACCENT, shade(ACCENT, -0.28), shade(ACCENT, -0.52)];

/**
 * Liderlik tablosu kartı.
 * rows: [{ rank, name, avatarUrl, main, unit, sub }]
 */
async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
  if (!available()) return null;
  const W = 900;
  const ROW = 76;
  const HEAD = 128;
  const H = HEAD + rows.length * ROW + 44;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);

  label(ctx, category, 56, 62, { color: C.gold });
  text(ctx, fitText(ctx, title, 'xbold', 40, W - 112 - 140), 56, 108, { size: 40 });
  ctx.fillStyle = C.text;
  if (pages > 1) label(ctx, `Page ${page}/${pages}`, W - 56, 108, { align: 'right', size: 13 });

  const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
  rows.forEach((row, i) => {
    const y = HEAD + i * ROW;
    const top = row.rank <= 3;
    roundRect(ctx, 40, y, W - 80, ROW - 10, 18);
    if (top) {
      const g = ctx.createLinearGradient(40, 0, W - 40, 0);
      g.addColorStop(0, `${MEDALS[row.rank - 1]}30`);
      g.addColorStop(1, `${MEDALS[row.rank - 1]}08`);
      ctx.fillStyle = g;
    } else ctx.fillStyle = C.panel;
    ctx.fill();
    ctx.strokeStyle = top ? `${MEDALS[row.rank - 1]}55` : C.line;
    ctx.lineWidth = 1.5;
    ctx.stroke();

    const cy = y + (ROW - 10) / 2;
    // Sıra rozeti
    ctx.beginPath();
    ctx.arc(86, cy, 21, 0, Math.PI * 2);
    ctx.fillStyle = top ? MEDALS[row.rank - 1] : 'rgba(255,255,255,0.08)';
    ctx.fill();
    text(ctx, String(row.rank), 86, cy + 8, { size: 22, align: 'center', color: top ? C.ink : C.muted });

    smallAvatar(ctx, avatars[i], row.name, 148, cy, 46);
    text(ctx, fitText(ctx, row.name, 'semi', 24, 380, 16), 190, row.sub ? cy - 1 : cy + 9, { weight: 'semi', size: 24 });
    if (row.sub) text(ctx, fitText(ctx, row.sub, 'regular', 16, 380, 12), 190, cy + 24, { weight: 'regular', size: 16, color: C.muted });

    const unitW = row.unit ? label(ctx, row.unit, W - 70, cy + 8, { align: 'right', size: 12, spacing: 2 }) : 0;
    text(ctx, row.main, W - 70 - (unitW ? unitW + 10 : 0), cy + 11, { size: 30, align: 'right', color: top ? C.goldLight : C.text });
  });
  return canvas.toBuffer('image/png');
}

/**
 * Maç sonucu kartı.
 * teams: { A: [{ name, avatarUrl, elo, delta }], B: [...] }, winner: 'A' | 'B'
 */
async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
  if (!available()) return null;
  const W = 1000;
  const rows = Math.max(teams.A.length, teams.B.length);
  const ROW = 68;
  const H = 170 + (64 + rows * ROW + 4) + 40;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);

  label(ctx, category, 56, 62, { color: C.gold });
  text(ctx, fitText(ctx, title, 'xbold', 40, W - 112), 56, 108, { size: 40 });
  ctx.fillStyle = C.text;
  if (subtitle) text(ctx, fitText(ctx, subtitle, 'regular', 20, W - 112, 14), 56, 142, { weight: 'regular', size: 20, color: C.muted });

  const colW = (W - 56 * 2 - 24) / 2;
  const sides = [
    ['A', 'Team A', ACCENT],
    ['B', 'Team B', NEUTRAL_B],
  ];
  for (const [i, [key, name, color]] of sides.entries()) {
    const x = 56 + i * (colW + 24);
    const y = 170;
    const won = phase === 'result' && winner === key;
    const colH = 64 + rows * ROW + 4;

    roundRect(ctx, x, y, colW, colH, 22);
    ctx.fillStyle = won ? withAlpha(color, 0.09) : C.panel;
    ctx.fill();
    ctx.strokeStyle = won ? withAlpha(color, 0.67) : C.line;
    ctx.lineWidth = won ? 2.5 : 1.5;
    ctx.stroke();

    ctx.beginPath();
    ctx.arc(x + 32, y + 34, 7, 0, Math.PI * 2);
    ctx.fillStyle = color;
    ctx.fill();
    label(ctx, name, x + 50, y + 40, { size: 15, color: C.text });
    if (won) {
      const bw = 104;
      roundRect(ctx, x + colW - bw - 24, y + 16, bw, 28, 14);
      ctx.fillStyle = C.gold;
      ctx.fill();
      label(ctx, 'Winner', x + colW - 24 - bw / 2, y + 36, { align: 'center', size: 12, color: C.ink, spacing: 1.5 });
    }

    const avatars = await Promise.all(teams[key].map((p) => loadAvatar(p.avatarUrl)));
    teams[key].forEach((p, r) => {
      const cy = y + 64 + r * ROW + ROW / 2 - 8;
      smallAvatar(ctx, avatars[r], p.name, x + 46, cy, 42);
      text(ctx, fitText(ctx, p.name, 'semi', 20, colW - 46 - 24 - 150, 14), x + 78, cy + 7, { weight: 'semi', size: 20 });
      if (phase === 'start') {
        if (p.role) text(ctx, p.role, x + colW - 24, cy - 2, { weight: 'semi', size: 18, align: 'right', color: C.goldLight });
        text(ctx, `${fmt(p.elo)} ELO`, x + colW - 24, p.role ? cy + 19 : cy + 6, { weight: 'regular', size: 14, align: 'right', color: C.muted });
      } else {
        const deltaColor = p.delta >= 0 ? C.goldLight : C.loss;
        text(ctx, `${p.delta >= 0 ? '+' : ''}${p.delta}`, x + colW - 24, cy - 2, { size: 22, align: 'right', color: deltaColor });
        text(ctx, `${fmt(p.elo)} ELO`, x + colW - 24, cy + 19, { weight: 'regular', size: 14, align: 'right', color: C.muted });
      }
    });
  }
  return canvas.toBuffer('image/png');
}

/* ------------------------------------------------------------------ */
/* Marka görselleri, bannerlar ve ek kartlar                           */
/* ------------------------------------------------------------------ */

/** Altın hexagon amblemi (logo ve banner süsü). */
function emblem(ctx, cx, cy, r, { alpha = 1, fill = true, diamond = true } = {}) {
  ctx.save();
  ctx.globalAlpha = alpha;
  const g = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
  g.addColorStop(0, C.goldLight);
  g.addColorStop(0.5, C.gold);
  g.addColorStop(1, shade(ACCENT, -0.45));
  hexagon(ctx, cx, cy, r);
  ctx.strokeStyle = g;
  ctx.lineWidth = r * 0.13;
  ctx.lineJoin = 'round';
  ctx.stroke();
  hexagon(ctx, cx, cy, r * 0.7);
  ctx.fillStyle = fill ? withAlpha(ACCENT, 0.14) : 'rgba(0,0,0,0)';
  ctx.fill();
  ctx.lineWidth = r * 0.04;
  ctx.stroke();
  if (diamond) {
    const d = r * 0.3;
    ctx.beginPath();
    ctx.moveTo(cx, cy - d);
    ctx.lineTo(cx + d, cy);
    ctx.lineTo(cx, cy + d);
    ctx.lineTo(cx - d, cy);
    ctx.closePath();
    ctx.fillStyle = g;
    ctx.fill();
  }
  ctx.restore();
}

/** Bot profil fotoğrafı (kare, Discord yuvarlak keser). */
function logo(size = 512) {
  if (!available()) return null;
  const canvas = canvasLib.createCanvas(size, size);
  const ctx = canvas.getContext('2d');
  const bg = ctx.createLinearGradient(0, 0, size, size);
  bg.addColorStop(0, BG);
  bg.addColorStop(1, shade(BG, 0.02));
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, size, size);
  const glow = ctx.createRadialGradient(size / 2, size / 2, 10, size / 2, size / 2, size * 0.55);
  glow.addColorStop(0, withAlpha(ACCENT, 0.08));
  glow.addColorStop(1, withAlpha(ACCENT, 0));
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, size, size);
  emblem(ctx, size / 2, size / 2, size * 0.34);
  return canvas.toBuffer('image/png');
}

/** Bot profil banner'ı (680x240 oranı, 2x). */
function brandBanner({ name, tagline }) {
  if (!available()) return null;
  const W = 680;
  const H = 240;
  const { canvas, ctx } = make(W, H);
  const bg = ctx.createLinearGradient(0, 0, W, H);
  bg.addColorStop(0, BG);
  bg.addColorStop(1, shade(BG, 0.02));
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, W, H);
  const glow = ctx.createRadialGradient(W * 0.82, H * 0.5, 10, W * 0.82, H * 0.5, W * 0.5);
  glow.addColorStop(0, withAlpha(ACCENT, 0.08));
  glow.addColorStop(1, withAlpha(ACCENT, 0));
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, W, H);
  ctx.fillStyle = 'rgba(255,255,255,0.035)';
  for (let x = 16; x < W; x += 22) for (let y = 16; y < H; y += 22) ctx.fillRect(x, y, 2, 2);
  emblem(ctx, W - 130, H / 2, 82, { alpha: 0.95 });
  emblem(ctx, W - 40, 30, 46, { alpha: 0.18, fill: false });
  emblem(ctx, W - 235, H - 20, 38, { alpha: 0.14, fill: false });
  label(ctx, 'Topluluk botu', 48, 92, { color: C.gold, size: 13, spacing: 4, locale: 'tr-TR' });
  text(ctx, fitText(ctx, name, 'xbold', 52, 360, 28), 48, 150, { size: 52 });
  ctx.fillStyle = C.text;
  roundRect(ctx, 48, 168, 56, 4, 2);
  ctx.fillStyle = C.gold;
  ctx.fill();
  text(ctx, fitText(ctx, tagline, 'regular', 17, 380, 12), 48, 204, { weight: 'regular', size: 17, color: C.muted });
  return canvas.toBuffer('image/png');
}

const bannerCache = new Map();

/** Panel mesajlarının üstüne konan başlık görseli. split: true ise iki taraflı (5v5) şerit deseni çizilir. */
function banner({ category, title, subtitle, accent = C.gold, split, locale = 'en-US' }) {
  if (!available()) return null;
  const key = JSON.stringify([category, title, subtitle, accent, split, locale]);
  if (bannerCache.has(key)) return bannerCache.get(key);
  const W = 900;
  const H = 240;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H, accent);

  if (split) {
    ctx.save();
    roundRect(ctx, 0, 0, W, H, 28);
    ctx.clip();
    ctx.fillStyle = withAlpha(ACCENT, 0.13);
    ctx.beginPath();
    ctx.moveTo(W * 0.69, 0);
    ctx.lineTo(W * 0.77, 0);
    ctx.lineTo(W * 0.67, H);
    ctx.lineTo(W * 0.59, H);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = 'rgba(255,255,255,0.05)';
    ctx.beginPath();
    ctx.moveTo(W * 0.79, 0);
    ctx.lineTo(W, 0);
    ctx.lineTo(W, H);
    ctx.lineTo(W * 0.69, H);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
  emblem(ctx, W - 118, H / 2, 92, { alpha: split ? 0.55 : 0.9 });

  label(ctx, category, 56, 84, { color: accent, size: 14, spacing: 4, locale });
  text(ctx, fitText(ctx, title, 'xbold', 54, 560, 30), 56, 144, { size: 54 });
  ctx.fillStyle = C.text;
  roundRect(ctx, 56, 164, 60, 4, 2);
  ctx.fillStyle = accent;
  ctx.fill();
  if (subtitle) text(ctx, fitText(ctx, subtitle, 'regular', 20, 600, 14), 56, 204, { weight: 'regular', size: 20, color: C.muted });
  const png = canvas.toBuffer('image/png');
  bannerCache.set(key, png);
  return png;
}

/** Seviye atlama kartı. */
async function levelUp({ name, avatarUrl, level, reward }) {
  if (!available()) return null;
  const W = 760;
  const H = 220;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);
  drawAvatar(ctx, await loadAvatar(avatarUrl), name, 112, 110, 116);
  label(ctx, 'Level up', 214, 78, { color: C.gold, size: 14, spacing: 4 });
  text(ctx, fitText(ctx, name, 'xbold', 36, 330, 20), 214, 124, { size: 36 });
  ctx.fillStyle = C.text;
  if (reward) text(ctx, fitText(ctx, `New role: ${reward}`, 'regular', 17, 340, 12), 214, 160, { weight: 'regular', size: 17, color: C.muted });
  else text(ctx, 'Keep going!', 214, 160, { weight: 'regular', size: 17, color: C.muted });

  const cx = W - 110;
  const cy = H / 2;
  emblem(ctx, cx, cy, 72, { alpha: 0.92, diamond: false });
  label(ctx, 'Level', cx, cy - 20, { align: 'center', size: 11, spacing: 3 });
  text(ctx, String(level), cx, cy + 30, { size: String(level).length > 2 ? 34 : 44, align: 'center', color: C.goldLight });
  return canvas.toBuffer('image/png');
}

/** Cüzdan (bakiye) kartı. */
async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
  if (!available()) return null;
  const W = 760;
  const H = 260;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);
  drawAvatar(ctx, await loadAvatar(avatarUrl), name, 112, 130, 128);
  label(ctx, 'Wallet', 232, 80, { color: C.gold, size: 14, spacing: 4 });
  text(ctx, fitText(ctx, name, 'xbold', 34, W - 232 - 50, 20), 232, 120, { size: 34 });
  ctx.fillStyle = C.text;
  const w = text(ctx, fmt(balance), 232, 190, { size: 58, color: C.goldLight });
  label(ctx, currency, 232 + w + 14, 190, { size: 15, spacing: 3 });
  const parts = [`Rank #${position}`, streak > 0 ? `Daily streak ${streak} ${streak === 1 ? 'day' : 'days'}` : null].filter(Boolean);
  text(ctx, parts.join('   •   '), 232, 228, { weight: 'regular', size: 17, color: C.muted });
  return canvas.toBuffer('image/png');
}

/** Sohbet arkadaşı durum kartı. */
async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
  if (!available()) return null;
  const W = 900;
  const H = 330;
  const { canvas, ctx } = make(W, H);
  background(ctx, W, H);
  drawAvatar(ctx, null, name, 130, 140, 168, C.gold, true);

  const left = 258;
  label(ctx, style, left, 74, { color: C.gold, size: 14, spacing: 4, locale: 'tr-TR' });
  text(ctx, fitText(ctx, name, 'xbold', 44, 560, 24), left, 122, { size: 44 });
  ctx.fillStyle = C.text;

  label(ctx, 'Yakınlık', left, 170, { size: 13, spacing: 3, locale: 'tr-TR' });
  text(ctx, stage, left + 112, 171, { weight: 'semi', size: 22, color: C.goldLight });

  const barW = W - left - 56;
  const ratio = to === null ? 1 : (closeness - from) / (to - from);
  progressBar(ctx, left, 192, barW, 20, ratio);
  const progressText = to === null ? `${fmt(closeness)} puan  •  En yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`;
  text(ctx, progressText, left, 240, { weight: 'regular', size: 17, color: C.muted });

  const stats = [
    ['Birlikte', `${days} gün`],
    ['Seri', `${streak} gün`],
    ['Mesaj', fmt(messages)],
    ['Hafıza', hasNotes ? 'Var' : 'Henüz yok'],
  ];
  let x = left;
  for (const [k, v] of stats) {
    const kw = label(ctx, k, x, 292, { size: 11, spacing: 2, locale: 'tr-TR' });
    const vw = text(ctx, v, x + kw + 10, 293, { weight: 'semi', size: 17 });
    x += kw + vw + 40;
  }
  return canvas.toBuffer('image/png');
}

const soft = { available, rank, welcome, profile, leaderboard, matchResult, logo, brandBanner, banner, levelUp, wallet, companionCard };

// İki görsel stil: "flat" (varsayılan: düz siyah, keskin köşeli, tipografi odaklı) ve "soft" (yuvarlak, parıltılı eski tasarım).
const core = { canvasLib, make, fitText, loadAvatar, font, fmt, shade, ACCENT, BG, available };
const styles = {
  soft: () => soft,
  flat: () => ({ ...soft, ...require('./cardsFlat')(core) }),
  arcade: () => ({ ...soft, ...require('./cardsArcade')(core) }),
  western: () => ({ ...soft, ...require('./cardsWestern')(core) }),
  eboy: () => ({ ...soft, ...require('./cardsEboy')(core) }),
  minimal: () => ({ ...soft, ...require('./cardsMinimal')(core) }),
  ascii: () => ({ ...soft, ...require('./cardsAscii')(core) }),
  webcore: () => ({ ...soft, ...require('./cardsWebcore')(core) }),
};
module.exports = (styles[brand.style] ?? styles.ascii)();
module.exports.soft = soft;

// Hoş geldin kartı her stilde ASCII portreli (WELCOME_STYLE=card: stilin kendi kartı). Webcore kendi hoş geldin sayfasını kullanır.
const asciiWelcome = process.env.WELCOME_STYLE === 'card' || brand.style === 'webcore' ? null : require('./asciiWelcome')(core);
if (asciiWelcome) module.exports.welcome = asciiWelcome;

/** Kart dosya adı: içerik GIF ise .gif, değilse .png (Discord uzantıya göre gösterir; attachment:// referansı da bu adı kullanmalı). */
module.exports.fileName = (base, buf) => `${base}.${Buffer.isBuffer(buf) && buf.subarray(0, 3).toString() === 'GIF' ? 'gif' : 'png'}`;
