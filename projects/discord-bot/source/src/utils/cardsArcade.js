/**
 * "Arcade" görsel stili: 1-bit retro. Düşük çözünürlüklü gerçek bir piksel ızgarasında çizilir, eşiklenip (yalnızca siyah ve beyaz)
 * 4 katına büyütülür; kenarlar keskin kalır. Piksel yazı tipleri, çizgili pencere başlıkları, parçalı çubuklar ve noktalı (dithering)
 * avatarlar/küre kullanır. Gradyan, yuvarlak köşe ya da yumuşak gölge yoktur. cards.js içinden çekirdek yardımcılarla çağrılır.
 */
const path = require('node:path');

module.exports = (core) => {
  const { canvasLib, loadAvatar, fmt, ACCENT, BG, available } = core;
  if (!available()) return {};

  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PressStart2P-Regular.ttf'), 'Press Start 2P');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PixelifySans-Bold.ttf'), 'Pixelify Bold');

  const { createCanvas } = canvasLib;
  const SCALE = 4;
  const W = '#ffffff';
  const K = '#000000';

  const hexToRgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const ON = hexToRgb(ACCENT); // "beyaz" pikseller (BRAND_COLOR ile değişir)
  const OFF = hexToRgb(BG); // "siyah" pikseller (BRAND_BG ile değişir)

  /* ----------------------------- piksel ızgarası ---------------------------- */

  function grid(w, h) {
    const canvas = createCanvas(w, h);
    const ctx = canvas.getContext('2d');
    ctx.imageSmoothingEnabled = false;
    ctx.fillStyle = K;
    ctx.fillRect(0, 0, w, h);
    return { canvas, ctx, w, h };
  }

  /** Eşikler (1-bit), renkleri ayarlara göre eşler ve 4x büyütür. */
  function finish({ canvas, ctx, w, h }) {
    const img = ctx.getImageData(0, 0, w, h);
    const d = img.data;
    for (let i = 0; i < d.length; i += 4) {
      const lum = d[i] * 0.3 + d[i + 1] * 0.59 + d[i + 2] * 0.11;
      const c = lum >= 110 ? ON : OFF;
      d[i] = c[0];
      d[i + 1] = c[1];
      d[i + 2] = c[2];
      d[i + 3] = 255;
    }
    ctx.putImageData(img, 0, 0);
    const big = createCanvas(w * SCALE, h * SCALE);
    const bctx = big.getContext('2d');
    bctx.imageSmoothingEnabled = false;
    bctx.drawImage(canvas, 0, 0, w * SCALE, h * SCALE);
    return big.toBuffer('image/png');
  }

  const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16);
  const bayer = (x, y) => BAYER[(y & 3) * 4 + (x & 3)];

  const rect = (ctx, x, y, w, h, color = W) => {
    ctx.fillStyle = color;
    ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  };

  /** Verilen gri seviyesinde (0-1) noktalı dolgu. */
  function dither(ctx, x, y, w, h, level) {
    ctx.fillStyle = W;
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (level > bayer(x + i, y + j)) ctx.fillRect(x + i, y + j, 1, 1);
  }

  /* --------------------------------- yazı ----------------------------------- */

  const FONT = { ps: '"Press Start 2P"', px: '"Pixelify Bold"' };

  function setFont(ctx, f, size) {
    ctx.font = `${size}px ${FONT[f]}`;
  }

  const up = (s, tr = false) => String(s).replace(/\s*[•·]\s*/g, ' ').toLocaleUpperCase(tr ? 'tr-TR' : 'en-US');

  /** Piksel yazı. f: 'ps' (8px ızgara, etiket/sayı) ya da 'px' (16px, başlık/isim). Genişliği döner. */
  function t(ctx, str, x, y, { f = 'ps', size, align = 'left', color = W, upper = true, tr = false } = {}) {
    const s = upper ? up(str, tr) : String(str);
    const sz = size ?? (f === 'ps' ? 8 : 16);
    setFont(ctx, f, sz);
    ctx.textBaseline = 'top';
    ctx.textAlign = 'left';
    ctx.fillStyle = color;
    const width = Math.round(ctx.measureText(s).width);
    const ox = align === 'right' ? x - width : align === 'center' ? Math.round(x - width / 2) : x;
    // Pixelify Sans'ın üst boşluğu farklı olduğundan dikey ofset
    ctx.fillText(s, Math.round(ox), Math.round(y + (f === 'px' ? -3 : 0)));
    return width;
  }

  function measure(ctx, str, f, size, tr = true) {
    setFont(ctx, f, size ?? (f === 'ps' ? 8 : 16));
    return Math.round(ctx.measureText(up(str, tr)).width);
  }

  /** Sığmayan metni "." ile keser. tr: kullanıcı/Türkçe metinler için Türkçe büyük harf kuralı. */
  function clip(ctx, str, f, size, maxW, tr = true) {
    let s = up(str, tr);
    if (measure(ctx, s, f, size, tr) <= maxW) return s;
    while (s.length > 1 && measure(ctx, `${s}.`, f, size, tr) > maxW) s = s.slice(0, -1);
    return `${s}.`;
  }

  /* ------------------------------- bileşenler ------------------------------- */

  const ICONS = {
    crown: ['1...1...1', '11.111.11', '111111111', '111111111'],
    star: ['...1...', '...1...', '1111111', '.11111.', '..111..', '.11.11.', '11...11'],
    coin: ['..111..', '.1...1.', '1..1..1', '1.111.1', '1..1..1', '.1...1.', '..111..'],
  };
  function icon(ctx, name, x, y, color = W) {
    ICONS[name].forEach((row, j) => [...row].forEach((c, i) => c === '1' && rect(ctx, x + i, y + j, 1, 1, color)));
    return ICONS[name][0].length;
  }

  /** Mac tarzı pencere: 1px çerçeve, çizgili başlık çubuğu. İçerik başlangıç y'sini döner. */
  function win(ctx, x, y, w, h, title, right, { hollow = false, tr = false } = {}) {
    // çerçeve (köşeler 1px kesik)
    rect(ctx, x + 1, y, w - 2, 1);
    rect(ctx, x + 1, y + h - 1, w - 2, 1);
    rect(ctx, x, y + 1, 1, h - 2);
    rect(ctx, x + w - 1, y + 1, 1, h - 2);
    const bar = 11;
    if (hollow) {
      rect(ctx, x + 1, y + bar - 1, w - 2, 1);
      const tw = title ? t(ctx, title, x + 5, y + 2, { tr }) : 0;
      if (right) t(ctx, right, x + w - 5, y + 2, { align: 'right', tr });
      void tw;
    } else {
      rect(ctx, x + 1, y + 1, w - 2, bar - 1);
      const tw = title ? t(ctx, title, x + 5, y + 2, { color: K, tr }) : 0;
      const rw = right ? t(ctx, right, x + w - 5, y + 2, { color: K, align: 'right', tr }) : 0;
      // çizgili dolgu (başlık ile sağ etiket arasında)
      const sx = x + 5 + tw + 4;
      const ex = x + w - 5 - rw - 4;
      for (const ly of [y + 3, y + 5, y + 7]) if (ex > sx) rect(ctx, sx, ly, ex - sx, 1, K);
    }
    return y + bar + 1;
  }

  /** Noktalı (dithering) avatar. Görsel yoksa noktalı zemin ve ortada baş harf. */
  function avatar(ctx, img, name, x, y, size) {
    if (img) {
      const tmp = createCanvas(size, size);
      const tctx = tmp.getContext('2d');
      tctx.imageSmoothingEnabled = true;
      tctx.drawImage(img, 0, 0, size, size);
      const d = tctx.getImageData(0, 0, size, size).data;
      for (let j = 0; j < size; j++) {
        for (let i = 0; i < size; i++) {
          const p = (j * size + i) * 4;
          const lum = (d[p] * 0.3 + d[p + 1] * 0.59 + d[p + 2] * 0.11) / 255;
          const g = Math.max(0, Math.min(1, (lum - 0.5) * 1.35 + 0.52));
          if (g > bayer(i, j)) rect(ctx, x + i, y + j, 1, 1);
        }
      }
    } else if (size <= 16) {
      rect(ctx, x, y, size, size);
      t(ctx, name?.[0] ?? '?', x + Math.floor(size / 2), y + Math.floor((size - 8) / 2), { color: K, align: 'center', tr: true });
    } else {
      dither(ctx, x, y, size, size, 0.28);
      const inner = Math.floor(size * 0.56);
      const ix = x + Math.floor((size - inner) / 2);
      const iy = y + Math.floor((size - inner) / 2);
      rect(ctx, ix, iy, inner, inner, K);
      const sz = inner >= 24 ? 16 : 8;
      t(ctx, name?.[0] ?? '?', ix + Math.floor(inner / 2), iy + Math.floor((inner - sz) / 2), { size: sz, align: 'center', tr: true });
    }
    // 1px çerçeve
    rect(ctx, x - 1, y - 1, size + 2, 1);
    rect(ctx, x - 1, y + size, size + 2, 1);
    rect(ctx, x - 1, y, 1, size);
    rect(ctx, x + size, y, 1, size);
  }

  /** Parçalı (blok) ilerleme çubuğu. */
  function segbar(ctx, x, y, w, h, ratio) {
    const n = Math.max(1, Math.floor((w + 1) / 4));
    const filled = Math.round(n * Math.max(0, Math.min(1, ratio)));
    for (let i = 0; i < n; i++) {
      const sx = x + i * 4;
      if (i < filled) rect(ctx, sx, y, 3, h);
      else {
        rect(ctx, sx, y, 3, 1);
        rect(ctx, sx, y + h - 1, 3, 1);
        rect(ctx, sx, y, 1, h);
        rect(ctx, sx + 2, y, 1, h);
      }
    }
  }

  /** Noktalı gölgelendirilmiş küre (ışık sol üstten). */
  function orb(ctx, cx, cy, r) {
    const L = [-0.55, -0.6, 0.58];
    for (let j = -r; j <= r; j++) {
      for (let i = -r; i <= r; i++) {
        const nx = i / r;
        const ny = j / r;
        const d2 = nx * nx + ny * ny;
        if (d2 > 1) continue;
        const nz = Math.sqrt(1 - d2);
        const lum = Math.max(0, nx * L[0] + ny * L[1] + nz * L[2]);
        const level = 0.05 + 0.95 * Math.pow(lum, 0.9);
        if (level > bayer(cx + i, cy + j)) rect(ctx, cx + i, cy + j, 1, 1);
      }
    }
  }

  /** İsim için yazı tipi: yalnızca harf içeriyorsa Pixelify (karakterli), rakam varsa Press Start 2P (rakamları net). */
  function nameFont(name, size = 16) {
    return /[\dğĞ]/.test(name) ? { f: 'ps', size: size >= 32 ? 16 : 8 } : { f: 'px', size };
  }

  /** Başlık: Press Start 2P 16px, sığmazsa en fazla 2 satıra böler; olmazsa 8px'e düşer. { lines, f, size, height } döner. */
  function headline(ctx, str, maxW) {
    const text = up(str, true);
    if (measure(ctx, text, 'ps', 16) <= maxW) return { lines: [text], size: 16, height: 18 };
    const two = wrap(ctx, text, 'ps', 16, maxW);
    if (two.length <= 2 && two.every((l) => measure(ctx, l, 'ps', 16) <= maxW)) return { lines: two, size: 16, height: two.length * 18 };
    return { lines: [clip(ctx, text, 'ps', 8, maxW)], size: 8, height: 10 };
  }

  function wrap(ctx, str, f, size, maxW) {
    const words = String(str).split(/\s+/);
    const lines = [];
    let line = '';
    for (const w of words) {
      const next = line ? `${line} ${w}` : w;
      if (measure(ctx, next, f, size, true) <= maxW || !line) line = next;
      else {
        lines.push(line);
        line = w;
      }
    }
    if (line) lines.push(line);
    return lines;
  }

  /* --------------------------------- kartlar -------------------------------- */

  const probe = () => createCanvas(1, 1).getContext('2d');

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const g = grid(234, 98);
    const { ctx } = g;
    win(ctx, 0, 0, 234, 98, 'Level card', `Rank #${position}`);
    avatar(ctx, await loadAvatar(avatarUrl), name, 9, 18, 44);

    const x0 = 62;
    const right = 226;
    const nf = nameFont(name);
    t(ctx, clip(ctx, name, nf.f, nf.size, right - x0), x0, 19, { f: nf.f, size: nf.size });
    t(ctx, `LV ${level}`, x0, 35, { size: 16 });
    t(ctx, `${fmt(xp)}/${fmt(need)} XP`, x0, 54);
    segbar(ctx, x0, 65, right - x0, 7, xp / need);

    [
      ['Total', fmt(totalXp)],
      ['Msgs', fmt(messages)],
      ['Voice', `${fmt(voiceMin)}m`],
    ].forEach(([k, v], i) => {
      const x = x0 + i * 56;
      t(ctx, k, x, 77);
      t(ctx, v, x, 87);
    });
    return finish(g);
  }

  async function welcome({ name, avatarUrl, server, count }) {
    const g = grid(250, 92);
    const { ctx } = g;
    win(ctx, 0, 0, 250, 92, 'Hoş geldin', `Üye #${fmt(count)}`, { tr: true });
    avatar(ctx, await loadAvatar(avatarUrl), name, 10, 20, 62);
    const x0 = 84;
    const maxW = 250 - x0 - 10;
    const nf = nameFont(name, 32);
    if (nf.f === 'px' && measure(ctx, name, 'px', 32) <= maxW) {
      t(ctx, clip(ctx, name, 'px', 32, maxW), x0, 22, { f: 'px', size: 32 });
    } else {
      const hl = headline(ctx, name, maxW);
      hl.lines.forEach((l, i) => t(ctx, l, x0, 20 + i * 18, { size: hl.size, upper: false }));
    }
    rect(ctx, x0, 60, maxW, 1);
    wrap(ctx, server, 'ps', 8, maxW)
      .slice(0, 2)
      .forEach((l, i) => t(ctx, clip(ctx, l, 'ps', 8, maxW), x0, 65 + i * 9));
    return finish(g);
  }

  async function profile({ name, avatarUrl, games }) {
    const BLOCK = 38;
    const H = games.length ? 56 + games.slice(0, 3).length * (BLOCK + 5) + 3 : 62;
    const g = grid(250, H);
    const { ctx } = g;
    win(ctx, 0, 0, 250, H, '5v5 profile');
    avatar(ctx, await loadAvatar(avatarUrl), name, 9, 18, 32);
    const nf = nameFont(name);
    t(ctx, clip(ctx, name, nf.f, nf.size, 250 - 50 - 8), 50, 19, { f: nf.f, size: nf.size });
    t(ctx, games.length ? 'Match record' : 'No matches played yet.', 50, 36);
    if (!games.length) return finish(g);

    const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];
    games.slice(0, 3).forEach((gm, i) => {
      const x = 8;
      const w = 234;
      const y = 56 + i * (BLOCK + 5);
      // çerçeve + başlık şeridi
      rect(ctx, x, y, w, 1);
      rect(ctx, x, y + BLOCK - 1, w, 1);
      rect(ctx, x, y, 1, BLOCK);
      rect(ctx, x + w - 1, y, 1, BLOCK);
      rect(ctx, x, y, w, 10);
      const rn = ROMAN[gm.tier.level - 1] ?? '';
      t(ctx, `${gm.name}`, x + 4, y + 1, { color: K, tr: true });
      t(ctx, gm.tier.label ?? `${gm.tier.name} ${rn}`, x + w - 4, y + 1, { color: K, align: 'right' });
      // ELO (büyük)
      t(ctx, fmt(gm.elo), x + 6, y + 15, { size: 16 });
      const total = gm.wins + gm.losses;
      const rate = total ? gm.wins / total : 0;
      // W/L ve oran
      t(ctx, `${gm.wins}W ${gm.losses}L ${Math.round(rate * 100)}%`, x + 92, y + 14);
      segbar(ctx, x + 92, y + 26, 92, 5, rate);
      // form
      gm.form.slice(-5).forEach((raw, di) => {
        const r = raw === 'G' ? 'W' : raw === 'M' ? 'L' : raw;
        const fx = x + w - 6 - (5 - di) * 8 + 2;
        if (r === 'W') rect(ctx, fx, y + 16, 6, 6);
        else {
          rect(ctx, fx, y + 16, 6, 1);
          rect(ctx, fx, y + 21, 6, 1);
          rect(ctx, fx, y + 16, 1, 6);
          rect(ctx, fx + 5, y + 16, 1, 6);
        }
      });
      if (gm.form.length) t(ctx, 'Form', x + w - 6 - 5 * 8 + 2, y + 26, { size: 8 });
    });
    return finish(g);
  }

  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    const ROW = 28;
    const hl = headline(probe(), title, 207);
    const top = 16 + hl.height + 6;
    const H = top + rows.length * ROW + 6;
    const g = grid(225, H);
    const { ctx } = g;
    win(ctx, 0, 0, 225, H, category, pages > 1 ? `Page ${page}/${pages}` : '');
    hl.lines.forEach((l, i) => t(ctx, l, 9, 16 + i * 18, { size: hl.size, upper: false }));
    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    rows.forEach((row, i) => {
      const y = top + i * ROW;
      const first = row.rank === 1;
      if (first) rect(ctx, 6, y, 213, ROW - 2);
      const ink = first ? K : W;
      t(ctx, String(row.rank).padStart(2, '0'), 10, y + 10, { color: ink });
      if (first) rect(ctx, 28, y + 1, 24, 24, K);
      avatar(ctx, avatars[i], row.name, 30, y + 2, 20);
      const nx = 58;
      const nf = nameFont(row.name);
      const nameY = nf.f === 'px' ? y + 6 : y + 5;
      t(ctx, clip(ctx, row.name, nf.f, nf.size, 112), nx, nameY, { f: nf.f, size: nf.size, color: ink });
      if (first) icon(ctx, 'crown', nx + 112 - 10, y + 2, K);
      if (row.sub) t(ctx, clip(ctx, row.sub, 'ps', 8, 112, false), nx, y + 18, { color: ink });
      t(ctx, row.main, 214, y + 7, { align: 'right', color: ink });
      if (row.unit) t(ctx, row.unit, 214, y + 17, { align: 'right', color: ink });
    });
    return finish(g);
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const pc = probe();
    const hl = headline(pc, title, 232);
    const subLines = subtitle ? wrap(pc, subtitle, 'ps', 8, 232).slice(0, 2) : [];
    const ROW = 15;
    const rows = Math.max(teams.A.length, teams.B.length);
    const teamH = 12 + rows * ROW + 3;
    const top = 16 + hl.height + (subLines.length ? subLines.length * 9 + 4 : 0) + 4;
    const H = top + teamH * 2 + 8 + 6;
    const g = grid(250, H);
    const { ctx } = g;
    win(ctx, 0, 0, 250, H, category);
    hl.lines.forEach((l, i) => t(ctx, l, 9, 16 + i * 18, { size: hl.size, upper: false }));
    subLines.forEach((l, i) => t(ctx, l, 9, 16 + hl.height + 2 + i * 9, { tr: true }));

    for (const [i, key] of ['A', 'B'].entries()) {
      const y = top + i * (teamH + 8);
      const won = phase === 'result' && winner === key;
      const filled = phase === 'start' ? key === 'A' : won;
      const label = `Team ${key}`;
      win(ctx, 6, y, 238, teamH, label, won ? 'Winner' : '', { hollow: !filled });
      if (won) icon(ctx, 'crown', 6 + 5 + measure(ctx, label, 'ps', 8, false) + 4, y + 3, K);
      const avatars = await Promise.all(teams[key].map((p) => loadAvatar(p.avatarUrl)));
      teams[key].forEach((p, r) => {
        const ry = y + 13 + r * ROW;
        avatar(ctx, avatars[r], p.name, 12, ry, 12);
        t(ctx, clip(ctx, p.name, 'ps', 8, 130), 30, ry + 2);
        if (phase === 'start') {
          if (p.role) t(ctx, p.role, 186, ry + 2, { align: 'right' });
          t(ctx, fmt(p.elo), 236, ry + 2, { align: 'right' });
        } else {
          t(ctx, fmt(p.elo), 178, ry + 2, { align: 'right' });
          t(ctx, `${p.delta >= 0 ? '+' : '-'}${Math.abs(p.delta)}`, 236, ry + 2, { align: 'right' });
        }
      });
    }
    return finish(g);
  }

  async function levelUp({ name, avatarUrl, level, reward }) {
    const W = 230;
    const g = grid(W, 58);
    const { ctx } = g;
    win(ctx, 0, 0, W, 58, 'Level up');
    avatar(ctx, await loadAvatar(avatarUrl), name, 9, 18, 34);
    const textW = W - 52 - 46;
    const nf = nameFont(name);
    t(ctx, clip(ctx, name, nf.f, nf.size, textW), 52, 19, { f: nf.f, size: nf.size });
    t(ctx, reward ? clip(ctx, `Role: ${reward}`, 'ps', 8, textW) : 'Keep going!', 52, 38);
    const bx = W - 42;
    rect(ctx, bx, 17, 34, 34);
    rect(ctx, bx + 2, 19, 30, 30, K);
    t(ctx, 'LV', bx + 17, 22, { align: 'center' });
    t(ctx, String(level), bx + 17, String(level).length > 2 ? 34 : 33, { align: 'center', size: String(level).length > 2 ? 8 : 16 });
    return finish(g);
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const g = grid(190, 66);
    const { ctx } = g;
    win(ctx, 0, 0, 190, 66, 'Wallet', `Rank #${position}`);
    avatar(ctx, await loadAvatar(avatarUrl), name, 9, 18, 40);
    const x0 = 58;
    const nf = nameFont(name);
    t(ctx, clip(ctx, name, nf.f, nf.size, 190 - x0 - 8), x0, 19, { f: nf.f, size: nf.size });
    icon(ctx, 'coin', x0, 40);
    t(ctx, fmt(balance), x0 + 11, 37, { size: 16 });
    t(ctx, streak > 0 ? `${currency} / ${streak}d streak` : currency, x0, 56);
    return finish(g);
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const g = grid(225, 96);
    const { ctx } = g;
    win(ctx, 0, 0, 225, 96, style, '', { tr: true });
    orb(ctx, 32, 56, 22);
    const x0 = 66;
    const nf = nameFont(name);
    t(ctx, clip(ctx, name, nf.f, nf.size, 225 - x0 - 8), x0, 19, { f: nf.f, size: nf.size });
    t(ctx, `Yakınlık ${stage}`, x0, 37, { tr: true });
    const ratio = to === null ? 1 : (closeness - from) / (to - from);
    segbar(ctx, x0, 48, 225 - x0 - 8, 7, ratio);
    t(ctx, to === null ? `${fmt(closeness)} puan` : `${fmt(closeness)}/${fmt(to)} puan`, x0, 58, { tr: true });
    [
      `Gün ${days}`,
      `Seri ${streak}`,
      `Mesaj ${fmt(messages)}`,
      `Not ${hasNotes ? 'var' : 'yok'}`,
    ].forEach((line, i) => {
      const x = x0 + (i % 2) * 80;
      const y = 72 + Math.floor(i / 2) * 10;
      t(ctx, line, x, y, { tr: true });
    });
    return finish(g);
  }

  const bannerCache = new Map();

  /** Panel başlığı: büyük piksel başlık (gerekirse 2 satır), sağda noktalı küre(ler). */
  function banner({ category, title, subtitle, split, locale }) {
    const tr = locale === 'tr-TR';
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const g = grid(225, 76);
    const { ctx } = g;
    rect(ctx, 0, 0, 225, 1);
    rect(ctx, 0, 75, 225, 1);
    if (split) {
      orb(ctx, 176, 38, 32);
      orb(ctx, 214, 38, 28);
    } else {
      orb(ctx, 192, 38, 42);
    }
    const labelW = measure(ctx, category, 'ps', 8, tr) + 6;
    rect(ctx, 10, 8, labelW, 10);
    t(ctx, category, 13, 9, { color: K, tr });
    const hl = headline(ctx, title, split ? 140 : 150);
    hl.lines.forEach((l, i) => t(ctx, l, 10, 23 + i * 18, { size: hl.size, upper: false }));
    // alt yazı yalnızca tek satıra sığıyorsa gösterilir
    if (subtitle && measure(ctx, subtitle, 'ps', 8, tr) <= 150 && hl.lines.length < 2) t(ctx, subtitle, 10, 64, { tr });
    const png = finish(g);
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: noktalı küre. */
  function logo(size = 512) {
    const n = Math.max(32, Math.round(size / SCALE));
    const g = grid(n, n);
    orb(g.ctx, Math.floor(n / 2), Math.floor(n / 2), Math.floor(n * 0.4));
    return finish(g);
  }

  function brandBanner({ name, tagline }) {
    const g = grid(170, 60);
    const { ctx } = g;
    orb(ctx, 146, 30, 26);
    rect(ctx, 0, 0, 170, 1);
    rect(ctx, 0, 59, 170, 1);
    const nf = nameFont(name, 32);
    const big = nf.size === 32 && measure(ctx, name, nf.f, 32) <= 112;
    const f = big ? nf : { f: nf.f, size: nf.f === 'px' ? 16 : 8 };
    t(ctx, clip(ctx, name, f.f, f.size, 116), 10, big ? 9 : 10, { f: f.f, size: f.size });
    const parts = String(tagline).split(/\s*[•·|]\s*/).filter(Boolean).slice(0, big ? 2 : 4);
    parts.forEach((part, i) => t(ctx, clip(ctx, part, 'ps', 8, 112, true), 10, (big ? 36 : 26) + i * 8, { tr: true }));
    return finish(g);
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
