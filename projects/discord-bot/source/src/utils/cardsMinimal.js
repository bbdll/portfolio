/**
 * "Minimal" görsel stili: sade. Tam siyah zemin, ince (hairline) çizgiler, bol boşluk, serif (Playfair Display) başlıklar ve
 * isimler, geniş harf aralıklı küçük etiketler, ince sayılar, halkalı siyah-beyaz portreler ve ay (hilal) motifi. Süs, çıkartma, eğim ya da
 * doku yoktur; tek ayrıntı zemindeki çok hafif ışıltı ve çerçeve çizgisidir. cards.js içinden çekirdek yardımcılarla çağrılır.
 */
const path = require('node:path');

module.exports = (core) => {
  const { canvasLib, make, loadAvatar, fmt, ACCENT, BG, available } = core;
  if (!available()) return {};

  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PlayfairDisplay-Regular.ttf'), 'Playfair Display');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PlayfairDisplay-Italic.ttf'), 'Playfair Display Italic');

  const FONT = {
    serif: '"Playfair Display"',
    italic: '"Playfair Display Italic"',
    sans: '"Inter"',
    semi: '"Inter SemiBold"',
  };

  const hexToRgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const alpha = (hex, a) => {
    const [r, g, b] = hexToRgb(hex);
    return `rgba(${r},${g},${b},${a})`;
  };

  const WHITE = ACCENT;
  const TEXT = '#f4f4f4';
  const MUTED = '#8a8a8a';
  const LINE = alpha(ACCENT, 0.2);
  const FAINT = alpha(ACCENT, 0.1);
  const clamp01 = (n) => Math.max(0, Math.min(1, n));

  /* ------------------------------- temel yardımcılar ------------------------------- */

  const up = (s, tr = false) => String(s).toLocaleUpperCase(tr ? 'tr-TR' : 'en-US');

  function setFont(ctx, font, size, spacing = 0) {
    ctx.font = `${size}px ${FONT[font]}`;
    ctx.letterSpacing = `${spacing}px`;
  }

  function width(ctx, value, font, size, spacing = 0) {
    setFont(ctx, font, size, spacing);
    const w = ctx.measureText(String(value)).width;
    ctx.letterSpacing = '0px';
    return w;
  }

  /** Metin çizer, genişliği döner. */
  function txt(ctx, value, x, y, { font = 'sans', size = 16, color = TEXT, align = 'left', spacing = 0, upper = false, tr = false } = {}) {
    const v = upper ? up(value, tr) : String(value);
    setFont(ctx, font, size, spacing);
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = color;
    const w = ctx.measureText(v).width;
    ctx.fillText(v, x, y);
    ctx.letterSpacing = '0px';
    return w;
  }

  /** Geniş harf aralıklı küçük büyük harf etiket. */
  function label(ctx, value, x, y, { color = MUTED, align = 'left', size = 10, spacing = 2.6, tr = false, font = 'semi' } = {}) {
    return txt(ctx, value, x, y, { font, size, color, align, spacing, upper: true, tr });
  }

  /** Genişliğe sığacak şekilde küçültür; gerekirse "…" ile keser. */
  function fit(ctx, value, { font, size, max, min = 12, spacing = 0, upper = false, tr = false }) {
    let v = upper ? up(value, tr) : String(value);
    let s = size;
    while (width(ctx, v, font, s, spacing) > max && s > min) s -= 1;
    while (v.length > 1 && width(ctx, v, font, s, spacing) > max) v = `${v.slice(0, -2)}…`;
    return { text: v, size: s };
  }

  function wrap(ctx, value, font, size, max) {
    const lines = [];
    let line = '';
    for (const word of String(value).split(/\s+/)) {
      const next = line ? `${line} ${word}` : word;
      if (width(ctx, next, font, size) <= max || !line) line = next;
      else {
        lines.push(line);
        line = word;
      }
    }
    if (line) lines.push(line);
    return lines;
  }

  /* ------------------------------------ zemin ------------------------------------ */

  /** Yumuşak, renksiz ışık hüzmesi (radyal): merkezde `a` opaklık, kenarda sıfır. */
  function glow(ctx, cx, cy, r, a = 0.1) {
    const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
    g.addColorStop(0, alpha(ACCENT, a));
    g.addColorStop(0.5, alpha(ACCENT, a * 0.35));
    g.addColorStop(1, alpha(ACCENT, 0));
    ctx.fillStyle = g;
    ctx.fillRect(cx - r, cy - r, r * 2, r * 2);
  }

  /** Dikey beyazdan griye geçiş (metalik yazı dolgusu). top/bottom = yazının üst ve alt y'si. */
  function vgrad(ctx, top, bottom, from = '#ffffff', to = '#a9a9a9') {
    const g = ctx.createLinearGradient(0, top, 0, bottom);
    g.addColorStop(0, from);
    g.addColorStop(1, to);
    return g;
  }

  /** Tam siyah zemin; üstten stüdyo ışığı, ışığı yakalayan yuvarlak köşeli ince çerçeve ve üst kenarda parlak çizgi. */
  function surface(ctx, w, h, { frame = true } = {}) {
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, w, h);
    const lx = w * 0.26;
    const ly = -h * 0.2;
    const spot = ctx.createRadialGradient(lx, ly, 0, lx, ly, Math.max(w, h) * 1.0);
    spot.addColorStop(0, alpha(ACCENT, 0.062));
    spot.addColorStop(0.55, alpha(ACCENT, 0.018));
    spot.addColorStop(1, alpha(ACCENT, 0));
    ctx.fillStyle = spot;
    ctx.fillRect(0, 0, w, h);
    if (!frame) return;
    const fg = ctx.createLinearGradient(0, 0, w, h);
    fg.addColorStop(0, alpha(ACCENT, 0.55));
    fg.addColorStop(0.45, alpha(ACCENT, 0.13));
    fg.addColorStop(1, alpha(ACCENT, 0.3));
    ctx.beginPath();
    ctx.roundRect(10.5, 10.5, w - 21, h - 21, 16);
    ctx.strokeStyle = fg;
    ctx.lineWidth = 1;
    ctx.stroke();
    const hl = ctx.createLinearGradient(w * 0.12, 0, w * 0.88, 0);
    hl.addColorStop(0, alpha(ACCENT, 0));
    hl.addColorStop(0.5, alpha(ACCENT, 0.45));
    hl.addColorStop(1, alpha(ACCENT, 0));
    ctx.fillStyle = hl;
    ctx.fillRect(w * 0.12, 10, w * 0.76, 1);
  }

  const rule = (ctx, x1, y, x2, color = LINE, lw = 1) => {
    ctx.fillStyle = color;
    ctx.fillRect(x1, y - lw / 2, x2 - x1, lw);
  };

  const vrule = (ctx, x, y1, y2, color = LINE) => {
    ctx.fillStyle = color;
    ctx.fillRect(x - 0.5, y1, 1, y2 - y1);
  };

  function ring(ctx, cx, cy, r, color = WHITE, lw = 1) {
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.strokeStyle = color;
    ctx.lineWidth = lw;
    ctx.stroke();
  }

  /** Siyah-beyaz (hafif kontrastlı) yuvarlak portre, ışık yakalayan çift halka ve arkada yumuşak ışıma. Görsel yoksa serif italik baş harf. */
  function portrait(ctx, img, name, cx, cy, d, { halo = true } = {}) {
    const r = d / 2;
    if (d >= 60) glow(ctx, cx, cy, r * 2.4, 0.11);
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, r, 0, Math.PI * 2);
    ctx.clip();
    if (img) {
      const px = Math.max(48, Math.round(d * 2));
      const tmp = canvasLib.createCanvas(px, px);
      const t = tmp.getContext('2d');
      t.drawImage(img, 0, 0, px, px);
      const data = t.getImageData(0, 0, px, px);
      const p = data.data;
      for (let i = 0; i < p.length; i += 4) {
        const lum = (p[i] * 0.3 + p[i + 1] * 0.59 + p[i + 2] * 0.11) / 255;
        const v = Math.round(clamp01((lum - 0.5) * 1.12 + 0.5) * 255);
        p[i] = p[i + 1] = p[i + 2] = v;
        p[i + 3] = 255;
      }
      t.putImageData(data, 0, 0);
      ctx.drawImage(tmp, cx - r, cy - r, d, d);
    } else {
      const g = ctx.createLinearGradient(cx - r, cy - r, cx + r, cy + r);
      g.addColorStop(0, alpha(ACCENT, 0.16));
      g.addColorStop(1, alpha(ACCENT, 0.02));
      ctx.fillStyle = g;
      ctx.fillRect(cx - r, cy - r, d, d);
    }
    // kenarlara doğru hafif kararma (derinlik)
    const vg = ctx.createRadialGradient(cx, cy, r * 0.55, cx, cy, r);
    vg.addColorStop(0, 'rgba(0,0,0,0)');
    vg.addColorStop(1, 'rgba(0,0,0,0.38)');
    ctx.fillStyle = vg;
    ctx.fillRect(cx - r, cy - r, d, d);
    ctx.restore();
    if (!img) {
      const initial = up(name?.[0] ?? '?', true);
      txt(ctx, initial, cx, cy + d * 0.15, { font: 'italic', size: d * 0.46, align: 'center', color: vgrad(ctx, cy - d * 0.25, cy + d * 0.17, '#ffffff', '#bdbdbd') });
    }
    const rr = r + (d >= 60 ? 5 : 3);
    const rg = ctx.createLinearGradient(cx - rr, cy - rr, cx + rr, cy + rr);
    rg.addColorStop(0, alpha(ACCENT, 1));
    rg.addColorStop(0.55, alpha(ACCENT, 0.4));
    rg.addColorStop(1, alpha(ACCENT, 0.75));
    ring(ctx, cx, cy, rr, rg, d >= 60 ? 1.4 : 1.1);
    if (halo && d >= 90) ring(ctx, cx, cy, r + 13, FAINT, 1);
  }

  /** İnce ilerleme çizgisi: sönük zemin, soldan sağa parlayan dolgu, uçta ışımalı nokta. */
  function meter(ctx, x, y, w, ratio) {
    const r = clamp01(ratio);
    rule(ctx, x, y, x + w, alpha(ACCENT, 0.16), 2);
    if (r > 0) {
      const g = ctx.createLinearGradient(x, 0, x + w * r, 0);
      g.addColorStop(0, alpha(ACCENT, 0.35));
      g.addColorStop(1, alpha(ACCENT, 1));
      ctx.fillStyle = g;
      ctx.fillRect(x, y - 1, w * r, 2);
    }
    const hx = Math.max(x + 3, Math.min(x + w - 3, x + w * r));
    glow(ctx, hx, y, 16, 0.4);
    ctx.beginPath();
    ctx.arc(hx, y, 5.5, 0, Math.PI * 2);
    ctx.fillStyle = BG;
    ctx.fill();
    ctx.beginPath();
    ctx.arc(hx, y, 3.4, 0, Math.PI * 2);
    ctx.fillStyle = WHITE;
    ctx.fill();
  }

  /** Hilal: dolu beyaz daireden kaydırılmış siyah daire çıkarılır; etrafında ince halkalar. */
  function moon(ctx, cx, cy, r, { rings = true } = {}) {
    glow(ctx, cx, cy, r * 3, 0.1);
    if (rings) {
      for (const [k, a] of [[1.62, 0.24], [2.25, 0.14], [2.95, 0.08]]) ring(ctx, cx, cy, r * k, alpha(ACCENT, a), 1);
    }
    // Tam geometrik hilal: dış dairenin yayı + iç dairenin yayı (kenarda ince çizgi izi kalmasın diye kırpma/evenodd kullanılmaz).
    const ix = cx + r * 0.42;
    const iy = cy - r * 0.3;
    const ir = r * 0.86;
    const dx = ix - cx;
    const dy = iy - cy;
    const d = Math.hypot(dx, dy);
    const a = (r * r - ir * ir + d * d) / (2 * d);
    const alphaA = Math.acos(a / r);
    const phi = Math.atan2(dy, dx);
    const TAU = Math.PI * 2;
    const mod = (v) => ((v % TAU) + TAU) % TAU;
    const p1 = [cx + r * Math.cos(phi + alphaA), cy + r * Math.sin(phi + alphaA)];
    const p2 = [cx + r * Math.cos(phi - alphaA), cy + r * Math.sin(phi - alphaA)];
    const t2 = Math.atan2(p2[1] - iy, p2[0] - ix);
    const t1 = Math.atan2(p1[1] - iy, p1[0] - ix);
    const facing = phi + Math.PI; // iç dairede merkeze bakan yön
    const clockwise = mod(facing - t2) <= mod(t1 - t2);
    ctx.beginPath();
    ctx.arc(cx, cy, r, phi + alphaA, phi - alphaA + TAU, false);
    ctx.arc(ix, iy, ir, t2, t1, !clockwise);
    ctx.closePath();
    ctx.fillStyle = WHITE;
    ctx.fill();
  }

  /** Kesişen iki halka (takım karşılaşması): kesişim dolu. */
  function pair(ctx, cx, cy, r) {
    glow(ctx, cx, cy, r * 3.2, 0.1);
    const dx = r * 0.62;
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx - dx, cy, r, 0, Math.PI * 2);
    ctx.clip();
    ctx.beginPath();
    ctx.arc(cx + dx, cy, r, 0, Math.PI * 2);
    ctx.fillStyle = WHITE;
    ctx.fill();
    ctx.restore();
    ring(ctx, cx - dx, cy, r, alpha(ACCENT, 0.9), 1);
    ring(ctx, cx + dx, cy, r, alpha(ACCENT, 0.9), 1);
    for (const [k, a] of [[1.9, 0.14], [2.6, 0.08]]) ring(ctx, cx, cy, r * k, alpha(ACCENT, a), 1);
  }

  /** Küçük "W / L" noktaları: dolu = W, halka = L. */
  function form(ctx, x, y, list, gap = 16) {
    list.forEach((r, i) => {
      const cx = x + i * gap;
      ctx.beginPath();
      ctx.arc(cx, y, 4.2, 0, Math.PI * 2);
      if (r === 'W') {
        ctx.fillStyle = WHITE;
        ctx.fill();
      } else {
        ctx.strokeStyle = alpha(ACCENT, 0.55);
        ctx.lineWidth = 1.2;
        ctx.stroke();
      }
    });
  }

  /** Etiket + değer: küçük gri etiket, altında ince Inter sayı/metin. */
  function stat(ctx, name, value, x, y, { tr = false, size = 20, max = 130 } = {}) {
    label(ctx, name, x, y, { size: 9, tr });
    const v = fit(ctx, value, { font: 'sans', size, max, min: 12 });
    txt(ctx, v.text, x, y + size + 8, { font: 'sans', size: v.size });
  }

  /* ------------------------------------- kartlar ------------------------------------- */

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const W = 720;
    const H = 272;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    portrait(ctx, await loadAvatar(avatarUrl), name, 112, 112, 134);
    const x0 = 204;
    const right = W - 46;
    label(ctx, 'Level card', x0, 64);
    label(ctx, 'Level', right, 64, { align: 'right' });
    const lvSize = level > 99 ? 56 : 76;
    txt(ctx, String(level), right, 130, { size: lvSize, align: 'right', spacing: -2, color: vgrad(ctx, 130 - lvSize * 0.72, 130) });

    const n = fit(ctx, name, { font: 'serif', size: 42, max: right - x0 - 110, min: 20 });
    txt(ctx, n.text, x0, 112, { font: 'serif', size: n.size, color: vgrad(ctx, 112 - n.size * 0.72, 112, '#ffffff', '#cfcfcf') });
    const have = fmt(xp);
    const hw = txt(ctx, have, x0, 146, { size: 15 });
    txt(ctx, ` / ${fmt(need)} XP`, x0 + hw, 146, { size: 15, color: MUTED });
    label(ctx, `Rank #${position}`, right, 146, { align: 'right', color: TEXT, size: 10 });
    meter(ctx, x0, 166, right - x0, xp / need);

    rule(ctx, x0, 198, right, FAINT);
    [
      ['Total XP', fmt(totalXp)],
      ['Messages', fmt(messages)],
      ['Voice', `${fmt(voiceMin)} min`],
    ].forEach(([k, v], i) => stat(ctx, k, v, x0 + i * ((right - x0) / 3), 222));
    return canvas.toBuffer('image/png');
  }

  async function welcome({ name, avatarUrl, server, count }) {
    const W = 760;
    const H = 366;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);
    const cx = W / 2;

    portrait(ctx, await loadAvatar(avatarUrl), name, cx, 102, 120);
    label(ctx, 'Hoş geldin', cx, 206, { align: 'center', spacing: 5, size: 11, tr: true });
    const n = fit(ctx, name, { font: 'italic', size: 48, max: W - 140, min: 22 });
    txt(ctx, n.text, cx, 262, { font: 'italic', size: n.size, align: 'center', color: vgrad(ctx, 262 - n.size * 0.72, 262, '#ffffff', '#cfcfcf') });
    rule(ctx, cx - 70, 292, cx - 8);
    rule(ctx, cx + 8, 292, cx + 70);
    ctx.beginPath();
    ctx.arc(cx, 292, 2.2, 0, Math.PI * 2);
    ctx.fillStyle = WHITE;
    ctx.fill();
    const s = fit(ctx, server, { font: 'semi', size: 11, max: W - 160, min: 9, spacing: 3, upper: true, tr: true });
    txt(ctx, s.text, cx, 318, { font: 'semi', size: s.size, align: 'center', color: MUTED, spacing: 3 });
    label(ctx, `Üye #${fmt(count)}`, cx, 338, { align: 'center', size: 9, color: alpha(ACCENT, 0.45), tr: true });
    return canvas.toBuffer('image/png');
  }

  const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];

  async function profile({ name, avatarUrl, games }) {
    const W = 720;
    const ROW = 96;
    const shown = games.slice(0, 3);
    const top = 176;
    const H = shown.length ? top + shown.length * ROW + 44 : 196;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    portrait(ctx, await loadAvatar(avatarUrl), name, 96, 92, 84);
    const x0 = 166;
    label(ctx, '5v5 profile', x0, 66);
    const n = fit(ctx, name, { font: 'serif', size: 36, max: W - x0 - 46, min: 20 });
    txt(ctx, n.text, x0, 108, { font: 'serif', size: n.size });
    txt(ctx, shown.length ? 'Match record' : 'No matches played yet.', x0, 134, { size: 13, color: MUTED });

    rule(ctx, 46, top, W - 46, alpha(ACCENT, 0.5));
    shown.forEach((gm, i) => {
      const y = top + i * ROW;
      if (i > 0) rule(ctx, 46, y, W - 46, FAINT);
      const rn = ROMAN[gm.tier.level - 1] ?? '';
      const gname = fit(ctx, gm.name, { font: 'serif', size: 24, max: 190, min: 14 });
      txt(ctx, gname.text, 46, y + 44, { font: 'serif', size: gname.size });
      label(ctx, gm.tier.label ?? `${gm.tier.name} ${rn}`, 46, y + 68, { size: 9 });

      label(ctx, 'ELO', 264, y + 32, { size: 9 });
      txt(ctx, fmt(gm.elo), 264, y + 68, { size: 34, spacing: -0.5, color: vgrad(ctx, y + 68 - 25, y + 68) });

      const total = gm.wins + gm.losses;
      const rate = total ? gm.wins / total : 0;
      label(ctx, 'Record', 404, y + 32, { size: 9 });
      txt(ctx, `${gm.wins}W`, 404, y + 60, { size: 17 });
      txt(ctx, `${gm.losses}L`, 404 + 44, y + 60, { size: 17, color: MUTED });
      txt(ctx, `${Math.round(rate * 100)}%`, 404 + 150, y + 60, { size: 13, color: MUTED, align: 'right' });
      meter(ctx, 404, y + 74, 150, rate);

      const f = gm.form.slice(-5).map((r) => (r === 'G' ? 'W' : r === 'M' ? 'L' : r));
      if (f.length) {
        label(ctx, 'Form', W - 46, y + 32, { size: 9, align: 'right' });
        form(ctx, W - 46 - (f.length - 1) * 16 - 4, y + 58, f);
      }
    });
    if (shown.length) rule(ctx, 46, top + shown.length * ROW, W - 46, FAINT);
    return canvas.toBuffer('image/png');
  }

  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    const W = 660;
    const ROW = 60;
    const top = 140;
    const H = top + rows.length * ROW + 44;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    label(ctx, category, 46, 66, { max: 300 });
    if (pages > 1) label(ctx, `Page ${page} / ${pages}`, W - 46, 66, { align: 'right' });
    const t = fit(ctx, title, { font: 'serif', size: 38, max: W - 92, min: 20 });
    txt(ctx, t.text, 46, 112, { font: 'serif', size: t.size });
    rule(ctx, 46, top, W - 46, alpha(ACCENT, 0.5));

    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    rows.forEach((row, i) => {
      const y = top + i * ROW;
      const first = row.rank === 1;
      if (first) {
        const band = ctx.createLinearGradient(46, 0, W - 46, 0);
        band.addColorStop(0, alpha(ACCENT, 0.11));
        band.addColorStop(1, alpha(ACCENT, 0));
        ctx.fillStyle = band;
        ctx.fillRect(46, y, W - 92, ROW);
      }
      if (i > 0) rule(ctx, 46, y, W - 46, FAINT);
      txt(ctx, String(row.rank).padStart(2, '0'), 46, y + 36, { size: 14, color: first ? TEXT : MUTED });
      portrait(ctx, avatars[i], row.name, 118, y + ROW / 2, 34, { halo: false });
      const n = fit(ctx, row.name, { font: 'semi', size: 16, max: 280, min: 11 });
      txt(ctx, n.text, 154, y + (row.sub ? 29 : 36), { font: 'semi', size: n.size, color: first ? WHITE : TEXT });
      if (row.sub) {
        const s = fit(ctx, row.sub, { font: 'sans', size: 12, max: 300, min: 9 });
        txt(ctx, s.text, 154, y + 47, { size: s.size, color: MUTED });
      }
      txt(ctx, row.main, W - 46, y + (row.unit ? 33 : 37), { size: 22, align: 'right', spacing: -0.3, color: first ? WHITE : TEXT });
      if (row.unit) label(ctx, row.unit, W - 46, y + 49, { align: 'right', size: 9 });
    });
    rule(ctx, 46, top + rows.length * ROW, W - 46, FAINT);
    return canvas.toBuffer('image/png');
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const W = 800;
    const colW = 328;
    const x1 = 46;
    const x2 = W - 46 - colW;
    const pc = canvasLib.createCanvas(1, 1).getContext('2d');
    const subLines = subtitle ? wrap(pc, subtitle, 'sans', 14, W - 92).slice(0, 2) : [];
    const ROW = 46;
    const rows = Math.max(teams.A.length, teams.B.length);
    const head = 160 + subLines.length * 22;
    const H = head + 44 + rows * ROW + 44;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    label(ctx, category, 46, 66);
    const t = fit(ctx, title, { font: 'serif', size: 44, max: W - 92, min: 22 });
    txt(ctx, t.text, 46, 116, { font: 'serif', size: t.size });
    subLines.forEach((l, i) => txt(ctx, l, 46, 146 + i * 22, { size: 14, color: MUTED }));

    for (const [i, key] of ['A', 'B'].entries()) {
      const x = i ? x2 : x1;
      const won = phase === 'result' && winner === key;
      label(ctx, `Team ${key}`, x, head + 4, { color: won ? WHITE : MUTED, size: 11, spacing: 3 });
      if (won) {
        label(ctx, 'Winner', x + colW, head + 4, { align: 'right', color: WHITE, size: 9 });
        ctx.beginPath();
        ctx.arc(x + colW - width(ctx, 'WINNER', 'semi', 9, 2.6) - 12, head + 1, 2.6, 0, Math.PI * 2);
        ctx.fillStyle = WHITE;
        ctx.fill();
      }
      if (won) {
        const wg = ctx.createLinearGradient(x, 0, x + colW, 0);
        wg.addColorStop(0, alpha(ACCENT, 1));
        wg.addColorStop(1, alpha(ACCENT, 0.35));
        rule(ctx, x, head + 16, x + colW, wg, 2);
      } else rule(ctx, x, head + 16, x + colW, LINE, 1);

      const list = teams[key];
      const avatars = await Promise.all(list.map((p) => loadAvatar(p.avatarUrl)));
      list.forEach((p, r) => {
        const y = head + 16 + r * ROW;
        if (r > 0) rule(ctx, x, y, x + colW, FAINT);
        const cy = y + ROW / 2 + 1;
        portrait(ctx, avatars[r], p.name, x + 16, cy, 24, { halo: false });
        const n = fit(ctx, p.name, { font: 'semi', size: 15, max: 150, min: 10 });
        const hasRole = phase === 'start' && p.role;
        txt(ctx, n.text, x + 42, cy + (hasRole ? -1 : 5), { font: 'semi', size: n.size });
        if (hasRole) label(ctx, p.role, x + 42, cy + 13, { size: 8, spacing: 2 });
        if (phase === 'start') {
          txt(ctx, fmt(p.elo), x + colW, cy + 6, { size: 16, align: 'right' });
        } else {
          txt(ctx, fmt(p.elo), x + colW - 62, cy + 5, { size: 14, color: MUTED, align: 'right' });
          const d = `${p.delta >= 0 ? '+' : '−'}${Math.abs(p.delta)}`;
          txt(ctx, d, x + colW, cy + 6, { font: 'semi', size: 16, align: 'right', color: p.delta >= 0 ? WHITE : MUTED });
        }
      });
      rule(ctx, x, head + 16 + list.length * ROW, x + colW, FAINT);
    }
    return canvas.toBuffer('image/png');
  }

  async function levelUp({ name, avatarUrl, level, reward }) {
    const W = 660;
    const H = 204;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    portrait(ctx, await loadAvatar(avatarUrl), name, 90, 102, 92, { halo: false });
    const x0 = 166;
    const split = W - 168;
    label(ctx, 'Level up', x0, 72);
    const n = fit(ctx, name, { font: 'serif', size: 32, max: split - x0 - 30, min: 16 });
    txt(ctx, n.text, x0, 114, { font: 'serif', size: n.size });
    const r = fit(ctx, reward ? `Role: ${reward}` : 'Keep going', { font: 'sans', size: 14, max: split - x0 - 30, min: 10 });
    txt(ctx, r.text, x0, 142, { size: r.size, color: MUTED });
    vrule(ctx, split, 52, H - 52);
    const cx = split + (W - 46 - split) / 2 + 8;
    label(ctx, 'Level', cx, 72, { align: 'center' });
    const s = String(level);
    const lvs = s.length > 3 ? 40 : s.length > 2 ? 52 : 68;
    txt(ctx, s, cx, 138, { size: lvs, align: 'center', spacing: -1.5, color: vgrad(ctx, 138 - lvs * 0.72, 138) });
    return canvas.toBuffer('image/png');
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const W = 640;
    const H = 230;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    portrait(ctx, await loadAvatar(avatarUrl), name, 92, 115, 100, { halo: false });
    const x0 = 176;
    const right = W - 46;
    label(ctx, 'Wallet', x0, 64);
    label(ctx, `Rank #${position}`, right, 64, { align: 'right', color: TEXT });
    const n = fit(ctx, name, { font: 'serif', size: 30, max: right - x0, min: 16 });
    txt(ctx, n.text, x0, 100, { font: 'serif', size: n.size });

    const cur = up(currency);
    const curW = width(ctx, cur, 'semi', 10, 2.6);
    const bal = fit(ctx, fmt(balance), { font: 'sans', size: 54, max: right - x0 - curW - 16, min: 22, spacing: -1.5 });
    const bw = txt(ctx, bal.text, x0, 166, { size: bal.size, spacing: -1.5, color: vgrad(ctx, 166 - bal.size * 0.72, 166) });
    label(ctx, currency, x0 + bw + 12, 166, { size: 10 });
    if (streak > 0) label(ctx, `${streak} day streak`, x0, 196, { size: 9 });
    return canvas.toBuffer('image/png');
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const W = 700;
    const H = 292;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    portrait(ctx, null, name, 110, 146, 118);
    const x0 = 214;
    const right = W - 46;
    const st = fit(ctx, style, { font: 'semi', size: 10, max: right - x0, min: 8, spacing: 2.6, upper: true, tr: true });
    txt(ctx, st.text, x0, 66, { font: 'semi', size: st.size, color: MUTED, spacing: 2.6 });
    const n = fit(ctx, name, { font: 'serif', size: 42, max: right - x0, min: 20 });
    txt(ctx, n.text, x0, 114, { font: 'serif', size: n.size });

    label(ctx, 'Yakınlık', x0, 150, { tr: true, size: 9 });
    txt(ctx, stage, x0 + 70, 152, { font: 'italic', size: 18 });
    const ratio = to === null ? 1 : (closeness - from) / (to - from);
    meter(ctx, x0, 172, right - x0, ratio);
    txt(ctx, to === null ? `${fmt(closeness)} puan · en yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, x0, 202, { size: 13, color: MUTED });

    rule(ctx, x0, 222, right, FAINT);
    [
      ['Birlikte', `${days} gün`],
      ['Seri', `${streak} gün`],
      ['Mesaj', fmt(messages)],
      ['Not', hasNotes ? 'var' : 'yok'],
    ].forEach(([k, v], i) => {
      const x = x0 + i * ((right - x0) / 4);
      label(ctx, k, x, 246, { tr: true, size: 9 });
      txt(ctx, v, x, 268, { size: 17, color: TEXT });
    });
    return canvas.toBuffer('image/png');
  }

  const bannerCache = new Map();

  /** Panel başlığı: etiket, serif başlık ve sağda hilal (ya da takım temalı kesişen halkalar). */
  function banner({ category, title, subtitle, split, locale }) {
    const tr = locale === 'tr-TR';
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const W = 900;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    const maxW = 540;
    const c = fit(ctx, category, { font: 'semi', size: 11, max: maxW, min: 8, spacing: 3.2, upper: true, tr });
    txt(ctx, c.text, 58, 78, { font: 'semi', size: c.size, color: MUTED, spacing: 3.2 });
    const t = fit(ctx, title, { font: 'serif', size: 62, max: maxW, min: 26 });
    txt(ctx, t.text, 58, 140, { font: 'serif', size: t.size, color: vgrad(ctx, 140 - t.size * 0.72, 140, '#ffffff', '#cfcfcf') });
    if (subtitle) {
      const s = fit(ctx, subtitle, { font: 'sans', size: 15, max: maxW, min: 10 });
      txt(ctx, s.text, 58, 178, { size: s.size, color: MUTED });
    }
    ctx.save();
    ctx.beginPath();
    ctx.rect(13, 13, W - 26, H - 26);
    ctx.clip();
    if (split) pair(ctx, W - 176, H / 2, 50);
    else moon(ctx, W - 156, H / 2, 48);
    ctx.restore();

    const png = canvas.toBuffer('image/png');
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: hilal ve ince halkalar. */
  function logo(size = 512) {
    const canvas = canvasLib.createCanvas(size, size);
    const ctx = canvas.getContext('2d');
    ctx.scale(size / 512, size / 512);
    surface(ctx, 512, 512, { frame: false });
    moon(ctx, 256, 256, 112);
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    const W = 680;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    surface(ctx, W, H);

    const n = fit(ctx, name, { font: 'serif', size: 64, max: 340, min: 28 });
    txt(ctx, n.text, 52, 124, { font: 'serif', size: n.size, color: vgrad(ctx, 124 - n.size * 0.72, 124, '#ffffff', '#cfcfcf') });
    const parts = String(tagline)
      .split(/\s*[•·|]\s*/)
      .filter(Boolean)
      .slice(0, 4)
      .join('   ·   ');
    const tg = fit(ctx, parts, { font: 'semi', size: 10, max: 360, min: 7, spacing: 2.4, upper: true, tr: true });
    txt(ctx, tg.text, 52, 166, { font: 'semi', size: tg.size, color: MUTED, spacing: 2.4 });
    ctx.save();
    ctx.beginPath();
    ctx.rect(13, 13, W - 26, H - 26);
    ctx.clip();
    moon(ctx, W - 118, H / 2, 40);
    ctx.restore();
    return canvas.toBuffer('image/png');
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
