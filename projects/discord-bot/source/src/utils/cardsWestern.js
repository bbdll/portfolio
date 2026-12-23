/**
 * "Western" görsel stili: kovboy afişi + e-boy. WANTED posteri, şerif yıldızı, mermi kemeri, tahta baskı yazıları,
 * dama deseni, zincir, kalp ve yıldızlar. Siyah zemin üzerinde siyah-beyaz; portreler yüksek kontrastlı siyah-beyaz fotoğraf.
 * cards.js içinden çekirdek yardımcılarla çağrılır ve aynı API'yi sunar.
 */
const path = require('node:path');

module.exports = (core) => {
  const { canvasLib, make, loadAvatar, fmt, shade, ACCENT, BG, available } = core;
  if (!available()) return {};

  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  const reg = (file, family) => canvasLib.GlobalFonts.registerFromPath(path.join(dir, file), family);
  reg('Sancreek-Regular.ttf', 'Sancreek');
  reg('AlfaSlabOne-Regular.ttf', 'Alfa Slab One');
  reg('SpecialElite-Regular.ttf', 'Special Elite');
  reg('PirataOne-Regular.ttf', 'Pirata One');

  const FONT = { display: '"Sancreek"', slab: '"Alfa Slab One"', elite: '"Special Elite"', gothic: '"Pirata One"' };
  const WHITE = ACCENT;
  const TEXT = '#f2f3f5';
  const MUTED = '#9a9a9a';
  const DIM = shade(ACCENT, -0.8);
  const MID = shade(ACCENT, -0.5);
  const INK = BG;

  /* ------------------------------ temel yardımcılar ------------------------------ */

  const up = (s, tr = true) => String(s).toLocaleUpperCase(tr ? 'tr-TR' : 'en-US');

  /** Metin çizer, genişliği döner. font: display | slab | elite | gothic. */
  function txt(ctx, value, x, y, { font = 'elite', size = 16, color = TEXT, align = 'left', spacing = 0, upper = false, tr = true } = {}) {
    const v = upper ? up(value, tr) : String(value);
    ctx.font = `${size}px ${FONT[font]}`;
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = color;
    ctx.letterSpacing = `${spacing}px`;
    const w = ctx.measureText(v).width;
    ctx.fillText(v, x, y);
    ctx.letterSpacing = '0px';
    return w;
  }

  /** Genişliğe sığacak şekilde küçültür; gerekirse "…" ile keser. */
  function fit(ctx, value, { font, size, max, min = 12, spacing = 0, upper = true, tr = true }) {
    let v = upper ? up(value, tr) : String(value);
    let s = size;
    const width = () => {
      ctx.font = `${s}px ${FONT[font]}`;
      ctx.letterSpacing = `${spacing}px`;
      const w = ctx.measureText(v).width;
      ctx.letterSpacing = '0px';
      return w;
    };
    while (width() > max && s > min) s -= 1;
    while (v.length > 1 && width() > max) v = `${v.slice(0, -2)}…`;
    return { text: v, size: s };
  }

  // Sabit tohumlu rastgele: aynı görsel her zaman aynı baskı dokusunu alır.
  const rng = (seed) => () => {
    seed = (seed * 1664525 + 1013904223) % 4294967296;
    return seed / 4294967296;
  };

  /** Siyah zemin + çok hafif baskı dokusu (kağıt tozu). */
  function poster(ctx, w, h, seed = 7) {
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, w, h);
    const rand = rng(seed + w * 3 + h);
    ctx.fillStyle = 'rgba(255,255,255,0.05)';
    const n = Math.floor((w * h) / 160);
    for (let i = 0; i < n; i++) ctx.fillRect(rand() * w, rand() * h, rand() < 0.15 ? 2 : 1, 1);
  }

  const stroke = (ctx, x, y, w, h, lw = 1, color = WHITE) => {
    ctx.strokeStyle = color;
    ctx.lineWidth = lw;
    ctx.strokeRect(x + lw / 2, y + lw / 2, w - lw, h - lw);
  };

  const rect = (ctx, x, y, w, h, color = WHITE) => {
    ctx.fillStyle = color;
    ctx.fillRect(x, y, w, h);
  };

  /* ------------------------------- süs öğeleri ---------------------------------- */

  /** Şerif yıldızı: topuzlu uçlar. */
  function star(ctx, cx, cy, R, { color = WHITE, tips = true } = {}) {
    ctx.fillStyle = color;
    ctx.beginPath();
    for (let i = 0; i < 10; i++) {
      const a = -Math.PI / 2 + (i * Math.PI) / 5;
      const r = i % 2 === 0 ? R * 0.8 : R * 0.36;
      const x = cx + Math.cos(a) * r;
      const y = cy + Math.sin(a) * r;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
    ctx.fill();
    if (tips) {
      for (let i = 0; i < 5; i++) {
        const a = -Math.PI / 2 + (i * 2 * Math.PI) / 5;
        ctx.beginPath();
        ctx.arc(cx + Math.cos(a) * R * 0.88, cy + Math.sin(a) * R * 0.88, R * 0.115, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  }

  function heart(ctx, cx, cy, s, { fill = true, color = WHITE, lw = 2 } = {}) {
    ctx.beginPath();
    ctx.moveTo(cx, cy + s * 0.95);
    ctx.bezierCurveTo(cx - s * 1.7, cy - s * 0.1, cx - s * 0.75, cy - s * 1.45, cx, cy - s * 0.5);
    ctx.bezierCurveTo(cx + s * 0.75, cy - s * 1.45, cx + s * 1.7, cy - s * 0.1, cx, cy + s * 0.95);
    ctx.closePath();
    if (fill) {
      ctx.fillStyle = color;
      ctx.fill();
    } else {
      ctx.strokeStyle = color;
      ctx.lineWidth = lw;
      ctx.stroke();
    }
  }

  /** Dama (checkerboard) şeridi: e-boy'un imzası. */
  function checker(ctx, x, y, w, h, size = 8) {
    for (let j = 0; j * size < h; j++) {
      for (let i = 0; i * size < w; i++) {
        ctx.fillStyle = (i + j) % 2 === 0 ? WHITE : BG;
        ctx.fillRect(x + i * size, y + j * size, Math.min(size, w - i * size), Math.min(size, h - j * size));
      }
    }
  }

  /** Zincir şeridi. */
  function chain(ctx, x, y, w, { color = MID } = {}) {
    ctx.strokeStyle = color;
    ctx.lineWidth = 2;
    const step = 12;
    for (let i = 0, cx = x + 8; cx < x + w - 6; i++, cx += step) {
      ctx.beginPath();
      if (i % 2 === 0) ctx.ellipse(cx, y, 9, 5, 0, 0, Math.PI * 2);
      else ctx.ellipse(cx, y, 3.5, 6, 0, 0, Math.PI * 2);
      ctx.stroke();
    }
  }

  /** Mermi (kovan): dolu ya da içi boş. */
  function bullet(ctx, x, y, w, h, filled) {
    ctx.beginPath();
    ctx.moveTo(x, y + h);
    ctx.lineTo(x, y + h * 0.4);
    ctx.quadraticCurveTo(x, y, x + w / 2, y);
    ctx.quadraticCurveTo(x + w, y, x + w, y + h * 0.4);
    ctx.lineTo(x + w, y + h);
    ctx.closePath();
    if (filled) {
      ctx.fillStyle = WHITE;
      ctx.fill();
      ctx.fillStyle = BG;
      ctx.fillRect(x, y + h * 0.72, w, 1.5);
    } else {
      ctx.strokeStyle = MID;
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }
  }

  /** Mermi kemeri ilerleme çubuğu. */
  function belt(ctx, x, y, w, h, ratio) {
    const bw = 9;
    const gap = 4;
    const n = Math.max(1, Math.floor((w + gap) / (bw + gap)));
    const filled = Math.round(n * Math.max(0, Math.min(1, ratio)));
    for (let i = 0; i < n; i++) bullet(ctx, x + i * (bw + gap), y, bw, h, i < filled);
  }

  /** Alt kenarı çatallı şerit (ribbon). */
  function ribbon(ctx, x, y, w, h, label, { filled = true, size = 14 } = {}) {
    const n = Math.min(10, h / 2);
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(x + w, y);
    ctx.lineTo(x + w - n, y + h / 2);
    ctx.lineTo(x + w, y + h);
    ctx.lineTo(x, y + h);
    ctx.lineTo(x + n, y + h / 2);
    ctx.closePath();
    if (filled) {
      ctx.fillStyle = WHITE;
      ctx.fill();
    } else {
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }
    txt(ctx, label, x + w / 2, y + h / 2 + size * 0.34, { font: 'elite', size, color: filled ? INK : WHITE, align: 'center', spacing: 2, upper: true });
  }

  /** Posteri çevreleyen çift çerçeve ve köşe yıldızları. */
  function frame(ctx, w, h, inset = 8) {
    stroke(ctx, inset, inset, w - inset * 2, h - inset * 2, 3);
    stroke(ctx, inset + 7, inset + 7, w - (inset + 7) * 2, h - (inset + 7) * 2, 1, MID);
    for (const [cx, cy] of [
      [inset + 7, inset + 7],
      [w - inset - 7, inset + 7],
      [inset + 7, h - inset - 7],
      [w - inset - 7, h - inset - 7],
    ]) {
      ctx.fillStyle = BG;
      ctx.fillRect(cx - 7, cy - 7, 14, 14);
      star(ctx, cx, cy, 7);
    }
  }

  /** Yüksek kontrastlı siyah-beyaz portre; görsel yoksa baş harfli yer tutucu. */
  function portrait(ctx, img, name, x, y, s, { ring = 3 } = {}) {
    rect(ctx, x, y, s, s);
    const inner = s - ring * 2;
    rect(ctx, x + ring, y + ring, inner, inner, BG);
    const pad = ring + 2;
    const ps = s - pad * 2;
    if (img) {
      const px = ps * 2;
      const tmp = canvasLib.createCanvas(px, px);
      const tctx = tmp.getContext('2d');
      tctx.drawImage(img, 0, 0, px, px);
      const data = tctx.getImageData(0, 0, px, px);
      const d = data.data;
      for (let i = 0; i < d.length; i += 4) {
        const lum = (d[i] * 0.3 + d[i + 1] * 0.59 + d[i + 2] * 0.11) / 255;
        const g = Math.max(0, Math.min(1, (lum - 0.5) * 1.55 + 0.5 - 0.03));
        const v = Math.round(g * 255);
        d[i] = d[i + 1] = d[i + 2] = v;
      }
      tctx.putImageData(data, 0, 0);
      ctx.drawImage(tmp, x + pad, y + pad, ps, ps);
    } else {
      rect(ctx, x + pad, y + pad, ps, ps, DIM);
      star(ctx, x + s / 2, y + s / 2, ps * 0.42, { color: shade(ACCENT, -0.7), tips: true });
      txt(ctx, (name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), x + s / 2, y + s / 2 + ps * 0.19, { font: 'slab', size: ps * 0.56, align: 'center', color: TEXT });
    }
  }

  /** Mermi/yıldız ayracı: "★ ★ ★" satırı. */
  function stars(ctx, cx, cy, n = 3, r = 5, gap = 16) {
    const start = cx - ((n - 1) * gap) / 2;
    for (let i = 0; i < n; i++) star(ctx, start + i * gap, cy, r);
  }

  /** Para yığını (altın sikkeler). */
  function coins(ctx, x, y, s) {
    for (let i = 0; i < 3; i++) {
      const cy = y + s * 0.62 - i * s * 0.2;
      ctx.fillStyle = i === 2 ? WHITE : BG;
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.ellipse(x + s / 2, cy, s * 0.5, s * 0.2, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
    }
    ctx.fillStyle = INK;
    txt(ctx, '$', x + s / 2, y + s * 0.34, { font: 'slab', size: s * 0.3, align: 'center', color: INK });
  }

  /* ---------------------------------- kartlar ----------------------------------- */

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const W = 934;
    const H = 320;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);

    // sol: şerif rozeti + seviye
    star(ctx, 150, 168, 112);
    ctx.fillStyle = BG;
    ctx.beginPath();
    ctx.arc(150, 168, 52, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = WHITE;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(150, 168, 47, 0, Math.PI * 2);
    ctx.stroke();
    txt(ctx, 'LEVEL', 150, 150, { font: 'elite', size: 12, align: 'center', spacing: 3 });
    txt(ctx, String(level), 150, 196, { font: 'slab', size: String(level).length > 2 ? 36 : 48, align: 'center' });

    const x0 = 292;
    const right = W - 44;
    ribbon(ctx, x0, 36, 150, 24, 'Level card', { size: 12 });
    ribbon(ctx, right - 132, 36, 132, 24, `Rank #${position}`, { filled: false, size: 12 });
    const n = fit(ctx, name, { font: 'gothic', size: 58, max: right - x0, min: 28 });
    txt(ctx, n.text, x0, 128, { font: 'gothic', size: n.size });

    txt(ctx, `${fmt(xp)} / ${fmt(need)} XP`, x0, 164, { font: 'elite', size: 17, color: MUTED });
    belt(ctx, x0, 176, right - x0, 34, xp / need);

    chain(ctx, x0, 232, right - x0);
    [
      ['Total XP', fmt(totalXp)],
      ['Messages', fmt(messages)],
      ['Voice', `${fmt(voiceMin)} min`],
    ].forEach(([k, v], i) => {
      const x = x0 + i * ((right - x0) / 3);
      txt(ctx, k, x, 262, { font: 'elite', size: 12, color: MUTED, spacing: 2, upper: true });
      txt(ctx, v, x, 292, { font: 'slab', size: 22 });
    });
    return canvas.toBuffer('image/png');
  }

  async function welcome({ name, avatarUrl, server, count }) {
    const W = 1000;
    const H = 380;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    checker(ctx, 24, 24, W - 48, 16, 8);
    checker(ctx, 24, H - 40, W - 48, 16, 8);

    portrait(ctx, await loadAvatar(avatarUrl), name, 64, 78, 224);
    const x0 = 332;
    txt(ctx, 'Hoş geldin', x0, 132, { font: 'display', size: 64, upper: true });
    stars(ctx, x0 + 24, 156, 3, 6, 18);
    const n = fit(ctx, name, { font: 'gothic', size: 70, max: W - x0 - 56, min: 30 });
    txt(ctx, n.text, x0, 246, { font: 'gothic', size: n.size });
    chain(ctx, x0, 270, W - x0 - 56);
    const s = fit(ctx, server, { font: 'elite', size: 20, max: W - x0 - 56 - 160, min: 12, upper: true, spacing: 1 });
    txt(ctx, s.text, x0, 312, { font: 'elite', size: s.size, color: MUTED, spacing: 1 });
    ribbon(ctx, W - 56 - 160, 292, 160, 28, `Üye #${fmt(count)}`, { size: 13 });
    return canvas.toBuffer('image/png');
  }

  const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];

  /** WANTED posteri: üstte WANTED, ortada portre ve isim, altta oyun başına ödül (ELO). */
  async function profile({ name, avatarUrl, games }) {
    const W = 760;
    const rows = games.slice(0, 3);
    const H = 506 + (rows.length ? rows.length * 96 : 50) + 24;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    checker(ctx, 24, 24, W - 48, 12, 6);

    txt(ctx, 'Wanted', W / 2, 112, { font: 'display', size: 84, align: 'center', upper: true });
    txt(ctx, 'Dead or alive', W / 2, 144, { font: 'elite', size: 16, align: 'center', spacing: 7, upper: true, color: MUTED });
    stars(ctx, W / 2, 168, 5, 6, 20);

    portrait(ctx, await loadAvatar(avatarUrl), name, W / 2 - 100, 188, 200);
    const n = fit(ctx, name, { font: 'gothic', size: 56, max: W - 120, min: 26 });
    txt(ctx, n.text, W / 2, 454, { font: 'gothic', size: n.size, align: 'center' });
    txt(ctx, '5v5 profile', W / 2, 480, { font: 'elite', size: 13, align: 'center', spacing: 4, upper: true, color: MUTED, tr: false });

    if (!rows.length) {
      txt(ctx, 'No matches played yet.', W / 2, 530, { font: 'elite', size: 18, align: 'center', color: MUTED });
      return canvas.toBuffer('image/png');
    }

    rows.forEach((g, i) => {
      const y = 506 + i * 96;
      chain(ctx, 44, y, W - 88);
      txt(ctx, g.name, 52, y + 34, { font: 'elite', size: 14, color: MUTED, spacing: 3, upper: true, tr: false });
      txt(ctx, g.tier.label ?? `${g.tier.name} ${ROMAN[g.tier.level - 1] ?? ''}`, 52, y + 68, { font: 'slab', size: 24, upper: true, tr: false });
      txt(ctx, fmt(g.elo), W / 2 + 10, y + 70, { font: 'slab', size: 44 });
      txt(ctx, 'ELO', W / 2 + 10 + 4, y + 30, { font: 'elite', size: 11, color: MUTED, spacing: 3, tr: false });
      const total = g.wins + g.losses;
      const rate = total ? g.wins / total : 0;
      txt(ctx, `${g.wins}W ${g.losses}L  ${Math.round(rate * 100)}%`, W - 52, y + 38, { font: 'elite', size: 18, align: 'right', tr: false });
      // form: W dolu yıldız, L içi boş yıldız
      const form = g.form.slice(-5);
      form.forEach((raw, di) => {
        const r = raw === 'G' ? 'W' : raw === 'M' ? 'L' : raw;
        const cx = W - 52 - (form.length - di - 0.5) * 22;
        if (r === 'W') star(ctx, cx, y + 64, 9);
        else {
          ctx.strokeStyle = MID;
          ctx.lineWidth = 1.5;
          ctx.beginPath();
          ctx.arc(cx, y + 64, 7, 0, Math.PI * 2);
          ctx.stroke();
        }
      });
    });
    return canvas.toBuffer('image/png');
  }

  /** MOST WANTED listesi. */
  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    const W = 900;
    const ROW = 76;
    const HEAD = 190;
    const H = HEAD + rows.length * ROW + 52;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    checker(ctx, 24, 24, W - 48, 12, 6);

    txt(ctx, 'Most wanted', W / 2, 98, { font: 'display', size: 62, align: 'center', upper: true, tr: false });
    stars(ctx, W / 2, 124, 5, 6, 20);
    const t = fit(ctx, title, { font: 'slab', size: 26, max: W - 200, min: 14, spacing: 2, tr: false });
    txt(ctx, t.text, W / 2, 162, { font: 'slab', size: t.size, align: 'center', spacing: 2 });
    ribbon(ctx, 52, 56, 100, 22, category, { size: 11 });
    if (pages > 1) ribbon(ctx, W - 152, 56, 100, 22, `Page ${page}/${pages}`, { filled: false, size: 11 });

    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    rows.forEach((row, i) => {
      const y = HEAD + i * ROW;
      const first = row.rank === 1;
      if (first) rect(ctx, 48, y, W - 96, ROW - 8);
      const ink = first ? INK : TEXT;
      const soft = first ? shade(ACCENT, -0.6) : MUTED;
      // sıra: ilk üç yıldız
      if (row.rank <= 3) {
        star(ctx, 88, y + (ROW - 8) / 2, 22, { color: first ? INK : WHITE });
        txt(ctx, String(row.rank), 88, y + (ROW - 8) / 2 + 7, { font: 'slab', size: 18, align: 'center', color: first ? WHITE : INK });
      } else {
        txt(ctx, String(row.rank).padStart(2, '0'), 88, y + (ROW - 8) / 2 + 9, { font: 'slab', size: 24, align: 'center', color: soft });
      }
      portrait(ctx, avatars[i], row.name, 128, y + 8, 52, { ring: 2 });
      const n = fit(ctx, row.name, { font: 'gothic', size: 32, max: 420, min: 16 });
      txt(ctx, n.text, 200, y + (row.sub ? 38 : 48), { font: 'gothic', size: n.size, color: ink });
      if (row.sub) txt(ctx, row.sub, 200, y + 58, { font: 'elite', size: 14, color: soft, tr: false });
      const uw = row.unit ? txt(ctx, row.unit, W - 76, y + 48, { font: 'elite', size: 12, color: soft, align: 'right', spacing: 2, upper: true, tr: false }) : 0;
      txt(ctx, row.main, W - 76 - (uw ? uw + 10 : 0), y + 50, { font: 'slab', size: 32, color: ink, align: 'right' });
      if (!first) {
        ctx.setLineDash([3, 5]);
        ctx.strokeStyle = DIM;
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.moveTo(60, y + ROW - 4);
        ctx.lineTo(W - 60, y + ROW - 4);
        ctx.stroke();
        ctx.setLineDash([]);
      }
    });
    chain(ctx, 52, H - 44, W - 104);
    return canvas.toBuffer('image/png');
  }

  /** SHOWDOWN: iki takım karşı karşıya. */
  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const W = 1000;
    const rows = Math.max(teams.A.length, teams.B.length);
    const ROW = 68;
    const HEAD = 210;
    const H = HEAD + 40 + 52 + rows * ROW + 56;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    checker(ctx, 24, 24, W - 48, 12, 6);

    ribbon(ctx, W / 2 - 90, 52, 180, 26, category, { size: 12 });
    const t = fit(ctx, title, { font: 'display', size: 62, max: W - 140, min: 26, tr: false });
    txt(ctx, t.text, W / 2, 140, { font: 'display', size: t.size, align: 'center', upper: false });
    if (subtitle) txt(ctx, subtitle, W / 2, 174, { font: 'elite', size: 16, align: 'center', color: MUTED, tr: false });
    stars(ctx, W / 2, 192, 3, 5, 16);

    const gap = 56;
    const colW = (W - 96 - gap) / 2;
    // ortada VS rozeti
    star(ctx, W / 2, HEAD + 60, 30);
    txt(ctx, 'VS', W / 2, HEAD + 67, { font: 'slab', size: 18, align: 'center', color: INK });

    for (const [i, key] of ['A', 'B'].entries()) {
      const x = 48 + i * (colW + gap);
      const won = phase === 'result' && winner === key;
      const filled = phase === 'start' ? key === 'A' : won;
      const y = HEAD + 40;
      if (filled) rect(ctx, x, y, colW, 40);
      else stroke(ctx, x, y, colW, 40, 2);
      txt(ctx, `Team ${key}`, x + 18, y + 27, { font: 'slab', size: 20, color: filled ? INK : TEXT, upper: true, tr: false, spacing: 2 });
      if (won) txt(ctx, 'Winner', x + colW - 18, y + 26, { font: 'elite', size: 13, color: INK, align: 'right', spacing: 3, upper: true, tr: false });

      const avatars = await Promise.all(teams[key].map((p) => loadAvatar(p.avatarUrl)));
      teams[key].forEach((p, r) => {
        const ry = y + 52 + r * ROW;
        portrait(ctx, avatars[r], p.name, x + 4, ry, 48, { ring: 2 });
        const n = fit(ctx, p.name, { font: 'gothic', size: 28, max: colW - 70 - 120, min: 14 });
        txt(ctx, n.text, x + 64, ry + 31, { font: 'gothic', size: n.size });
        if (phase === 'start') {
          if (p.role) txt(ctx, p.role, x + colW - 8, ry + 22, { font: 'slab', size: 16, align: 'right', upper: true, tr: false });
          txt(ctx, `${fmt(p.elo)} ELO`, x + colW - 8, ry + 44, { font: 'elite', size: 13, color: MUTED, align: 'right', tr: false });
        } else {
          txt(ctx, `${p.delta >= 0 ? '+' : '−'}${Math.abs(p.delta)}`, x + colW - 8, ry + 28, { font: 'slab', size: 26, align: 'right', color: p.delta >= 0 ? WHITE : MUTED });
          txt(ctx, `${fmt(p.elo)} ELO`, x + colW - 8, ry + 46, { font: 'elite', size: 13, color: MUTED, align: 'right', tr: false });
        }
        ctx.setLineDash([3, 5]);
        ctx.strokeStyle = DIM;
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.moveTo(x, ry + ROW - 8);
        ctx.lineTo(x + colW, ry + ROW - 8);
        ctx.stroke();
        ctx.setLineDash([]);
      });
    }
    chain(ctx, 52, H - 40, W - 104);
    return canvas.toBuffer('image/png');
  }

  async function levelUp({ name, avatarUrl, level, reward }) {
    const W = 760;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    portrait(ctx, await loadAvatar(avatarUrl), name, 40, 46, 148);
    ribbon(ctx, 216, 44, 150, 24, 'Level up', { size: 12 });
    const n = fit(ctx, name, { font: 'gothic', size: 50, max: 330, min: 22 });
    txt(ctx, n.text, 216, 118, { font: 'gothic', size: n.size });
    const r = reward ? fit(ctx, `Role: ${reward}`, { font: 'elite', size: 17, max: 330, min: 11, tr: true, upper: false }) : { text: 'Keep going!', size: 17 };
    txt(ctx, r.text, 216, 156, { font: 'elite', size: r.size, color: MUTED });
    chain(ctx, 216, 184, 330);
    // sağda yıldız rozeti
    star(ctx, 640, 124, 82);
    ctx.fillStyle = BG;
    ctx.beginPath();
    ctx.arc(640, 124, 38, 0, Math.PI * 2);
    ctx.fill();
    txt(ctx, 'LV', 640, 112, { font: 'elite', size: 11, align: 'center', spacing: 3 });
    txt(ctx, String(level), 640, 144, { font: 'slab', size: String(level).length > 2 ? 26 : 34, align: 'center' });
    return canvas.toBuffer('image/png');
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const W = 760;
    const H = 280;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);
    portrait(ctx, await loadAvatar(avatarUrl), name, 40, 52, 176);
    const x0 = 250;
    ribbon(ctx, x0, 46, 130, 24, 'Wallet', { size: 12 });
    const n = fit(ctx, name, { font: 'gothic', size: 40, max: W - x0 - 50, min: 18 });
    txt(ctx, n.text, x0, 112, { font: 'gothic', size: n.size });
    coins(ctx, x0, 128, 64);
    const bw = txt(ctx, fmt(balance), x0 + 78, 182, { font: 'slab', size: 54 });
    txt(ctx, currency, x0 + 78 + bw + 12, 182, { font: 'elite', size: 14, color: MUTED, spacing: 3, upper: true, tr: false });
    chain(ctx, x0, 208, W - x0 - 50);
    const parts = [`Rank #${position}`, streak > 0 ? `Daily streak ${streak} ${streak === 1 ? 'day' : 'days'}` : null].filter(Boolean);
    txt(ctx, parts.join('   ★   '), x0, 244, { font: 'elite', size: 16, color: MUTED });
    return canvas.toBuffer('image/png');
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const W = 900;
    const H = 356;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    frame(ctx, W, H);

    // sol: zincirli büyük kalp
    heart(ctx, 150, 156, 62);
    ctx.fillStyle = BG;
    heart(ctx, 150, 156, 44, { color: BG });
    txt(ctx, (name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), 150, 170, { font: 'slab', size: 50, align: 'center' });
    chain(ctx, 52, 262, 196);

    const x0 = 300;
    ribbon(ctx, x0, 40, 260, 24, style, { size: 12 });
    const n = fit(ctx, name, { font: 'gothic', size: 70, max: W - x0 - 50, min: 30 });
    txt(ctx, n.text, x0, 130, { font: 'gothic', size: n.size });

    txt(ctx, 'Yakınlık', x0, 172, { font: 'elite', size: 13, color: MUTED, spacing: 3, upper: true });
    txt(ctx, stage, x0 + 100, 173, { font: 'slab', size: 22, upper: true });
    // ilerleme: kalpler
    const ratio = to === null ? 1 : (closeness - from) / (to - from);
    const hearts = 10;
    const filled = Math.round(hearts * Math.max(0, Math.min(1, ratio)));
    for (let i = 0; i < hearts; i++) heart(ctx, x0 + 14 + i * 33, 206, 9, { fill: i < filled, color: i < filled ? WHITE : MID, lw: 1.5 });
    txt(ctx, to === null ? `${fmt(closeness)} puan · en yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, x0, 240, { font: 'elite', size: 15, color: MUTED });

    chain(ctx, x0, 262, W - x0 - 50);
    [
      ['Birlikte', `${days} gün`],
      ['Seri', `${streak} gün`],
      ['Mesaj', fmt(messages)],
      ['Not', hasNotes ? 'var' : 'yok'],
    ].forEach(([k, v], i) => {
      const x = x0 + i * ((W - 50 - x0) / 4);
      txt(ctx, k, x, 292, { font: 'elite', size: 11, color: MUTED, spacing: 2, upper: true });
      txt(ctx, v, x, 318, { font: 'slab', size: 18 });
    });
    return canvas.toBuffer('image/png');
  }

  const bannerCache = new Map();

  /** Panel başlığı: tabela. Dama şeritleri, dev western başlık, sağda şerif yıldızı. */
  function banner({ category, title, subtitle, split, locale = 'en-US' }) {
    const tr = locale === 'tr-TR';
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const W = 900;
    const H = 260;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H);
    checker(ctx, 0, 0, W, 16, 8);
    checker(ctx, 0, H - 16, W, 16, 8);
    stroke(ctx, 0, 0, W, H, 3);

    // sağda dev şerif yıldızı (+ split: ikinci küçük yıldız)
    star(ctx, W - 130, 130, 118);
    ctx.fillStyle = BG;
    ctx.beginPath();
    ctx.arc(W - 130, 130, 44, 0, Math.PI * 2);
    ctx.fill();
    if (split) {
      star(ctx, W - 130, 130, 24, { color: WHITE });
    } else {
      txt(ctx, String(category).slice(0, 3), W - 130, 142, { font: 'slab', size: 34, align: 'center', upper: true, tr });
    }

    ribbon(ctx, 44, 44, Math.max(90, String(category).length * 11 + 40), 24, category, { size: 12 });
    const t = fit(ctx, title, { font: 'display', size: 76, max: W - 330, min: 30, tr });
    txt(ctx, t.text, 44, 148, { font: 'display', size: t.size, upper: false });
    stars(ctx, 44 + 24, 172, 3, 6, 18);
    if (subtitle) {
      const s = fit(ctx, subtitle, { font: 'elite', size: 17, max: W - 330, min: 11, upper: false });
      txt(ctx, s.text, 44, 212, { font: 'elite', size: s.size, color: MUTED });
    }
    const png = canvas.toBuffer('image/png');
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: halkalı şerif yıldızı. */
  function logo(size = 512) {
    const { canvasLib: lib } = core;
    const canvas = lib.createCanvas(size, size);
    const ctx = canvas.getContext('2d');
    ctx.scale(size / 512, size / 512);
    poster(ctx, 512, 512, 3);
    ctx.strokeStyle = WHITE;
    ctx.lineWidth = 8;
    ctx.beginPath();
    ctx.arc(256, 256, 232, 0, Math.PI * 2);
    ctx.stroke();
    ctx.strokeStyle = MID;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(256, 256, 214, 0, Math.PI * 2);
    ctx.stroke();
    star(ctx, 256, 262, 170);
    ctx.fillStyle = BG;
    ctx.beginPath();
    ctx.arc(256, 262, 62, 0, Math.PI * 2);
    ctx.fill();
    star(ctx, 256, 262, 40, { tips: false });
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    const W = 680;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    poster(ctx, W, H, 5);
    checker(ctx, 0, 0, W, 12, 6);
    checker(ctx, 0, H - 12, W, 12, 6);
    star(ctx, W - 110, 120, 92);
    ctx.fillStyle = BG;
    ctx.beginPath();
    ctx.arc(W - 110, 120, 34, 0, Math.PI * 2);
    ctx.fill();
    star(ctx, W - 110, 120, 18, { tips: false });
    ribbon(ctx, 36, 36, 150, 22, 'Topluluk botu', { size: 11 });
    const n = fit(ctx, name, { font: 'display', size: 70, max: W - 260, min: 28 });
    txt(ctx, n.text, 36, 136, { font: 'display', size: n.size, upper: false });
    stars(ctx, 36 + 22, 158, 3, 5, 16);
    const t = fit(ctx, tagline, { font: 'elite', size: 16, max: W - 270, min: 10, upper: false });
    txt(ctx, t.text, 36, 196, { font: 'elite', size: t.size, color: MUTED });
    return canvas.toBuffer('image/png');
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
