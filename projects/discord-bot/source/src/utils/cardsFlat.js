/**
 * "Flat" görsel stili: düz siyah zemin, keskin köşeler, ince çizgiler, büyük harfli tipografi, kare avatarlar.
 * Gradyan, parıltı, nokta deseni ve yuvarlak köşe yok. Renk yerine dolu/içi boş (ters çevrilmiş) biçimlerle vurgu yapılır.
 * cards.js içinden çekirdek yardımcılarla çağrılır ve aynı API'yi sunar.
 */
module.exports = (core) => {
  const { canvasLib, make, loadAvatar, font, fmt, shade, ACCENT, BG, available } = core;

  const WHITE = ACCENT; // varsayılan beyaz; BRAND_COLOR ile değişirse tüm vurgu ögeleri o renge döner
  const TEXT = '#f2f3f5';
  const MUTED = '#9a9a9a';
  const DIM = shade(ACCENT, -0.78); // ince çizgiler
  const MID = shade(ACCENT, -0.55);
  const INK = BG;

  /* ------------------------------ temel çizim ------------------------------ */

  function frame(ctx, w, h) {
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = MID;
    ctx.lineWidth = 1;
    ctx.strokeRect(0.5, 0.5, w - 1, h - 1);
  }

  /** Büyük/küçük harf, harf aralığı ve hizalama destekli metin; genişliği döner. */
  function txt(ctx, value, x, y, { size = 24, weight = 'xbold', color = TEXT, align = 'left', spacing = 0, upper = false, locale = 'en-US' } = {}) {
    const v = upper ? String(value).toLocaleUpperCase(locale) : String(value);
    ctx.font = font(weight, size);
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = color;
    ctx.letterSpacing = `${spacing}px`;
    const width = ctx.measureText(v).width;
    ctx.fillText(v, x, y);
    ctx.letterSpacing = '0px';
    return width;
  }

  /** Verilen genişliğe sığacak şekilde küçültür, gerekirse "…" ile keser. */
  function fit(ctx, value, { size, max, min = 14, weight = 'xbold', spacing = 0, upper = false, locale = 'en-US' }) {
    let v = upper ? String(value).toLocaleUpperCase(locale) : String(value);
    let s = size;
    const measure = () => {
      ctx.font = font(weight, s);
      ctx.letterSpacing = `${spacing}px`;
      const w = ctx.measureText(v).width;
      ctx.letterSpacing = '0px';
      return w;
    };
    while (measure() > max && s > min) s -= 2;
    while (v.length > 1 && measure() > max) v = `${v.slice(0, -2)}…`;
    return { text: v, size: s };
  }

  const tag = (ctx, value, x, y, opts = {}) => txt(ctx, value, x, y, { size: 12, weight: 'semi', color: MUTED, spacing: 3, upper: true, ...opts });
  const rule = (ctx, x1, y, x2, color = DIM) => {
    ctx.fillStyle = color;
    ctx.fillRect(x1, y, x2 - x1, 1);
  };
  const vrule = (ctx, x, y1, y2, color = DIM) => {
    ctx.fillStyle = color;
    ctx.fillRect(x, y1, 1, y2 - y1);
  };

  /** Dolu (beyaz zemin, siyah yazı) ya da içi boş kutu içinde ortalanmış etiket. */
  function chip(ctx, value, x, y, w, h, { filled = true, size = 12, locale = 'en-US' } = {}) {
    if (filled) {
      ctx.fillStyle = WHITE;
      ctx.fillRect(x, y, w, h);
    } else {
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 1.5;
      ctx.strokeRect(x + 0.75, y + 0.75, w - 1.5, h - 1.5);
    }
    txt(ctx, value, x + w / 2, y + h / 2 + size * 0.36, { size, weight: 'semi', color: filled ? INK : WHITE, align: 'center', spacing: 2, upper: true, locale });
  }

  /** Kare avatar. Görsel yoksa beyaz kare ve siyah baş harf. */
  function avatar(ctx, img, name, x, y, size) {
    if (img) {
      ctx.drawImage(img, x, y, size, size);
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 1.5;
      ctx.strokeRect(x + 0.75, y + 0.75, size - 1.5, size - 1.5);
    } else {
      ctx.fillStyle = WHITE;
      ctx.fillRect(x, y, size, size);
      txt(ctx, (name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), x + size / 2, y + size / 2 + size * 0.17, { size: size * 0.5, color: INK, align: 'center' });
    }
  }

  function bar(ctx, x, y, w, ratio, h = 6) {
    ctx.fillStyle = DIM;
    ctx.fillRect(x, y, w, h);
    ctx.fillStyle = WHITE;
    ctx.fillRect(x, y, Math.max(2, w * Math.max(0, Math.min(1, ratio))), h);
  }

  /* ------------------------------- kartlar --------------------------------- */

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    if (!available()) return null;
    const W = 934;
    const H = 300;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);

    const img = await loadAvatar(avatarUrl);
    avatar(ctx, img, name, 40, 40, 220);

    const x0 = 296;
    const right = W - 40;
    tag(ctx, 'Level card', x0, 62);
    const n = fit(ctx, name, { size: 46, max: right - x0 - 160, min: 24, spacing: -1, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, x0, 62 + 14 + n.size * 0.8, { size: n.size, spacing: -1 });
    chip(ctx, `Rank #${position}`, right - 132, 40, 132, 34);

    txt(ctx, 'Level', right, 128, { size: 12, weight: 'semi', color: MUTED, spacing: 3, upper: true, align: 'right' });
    txt(ctx, String(level), right, 216, { size: 84, spacing: -3, align: 'right' });

    const barW = right - x0 - 170;
    txt(ctx, fmt(xp), x0, 178, { size: 24, weight: 'semi' });
    ctx.font = font('semi', 24);
    const xw = ctx.measureText(fmt(xp)).width;
    txt(ctx, ` / ${fmt(need)} XP`, x0 + xw, 178, { size: 24, weight: 'regular', color: MUTED });
    bar(ctx, x0, 196, barW, xp / need, 8);

    rule(ctx, x0, 236, right);
    const stats = [
      ['Total XP', fmt(totalXp)],
      ['Messages', fmt(messages)],
      ['Voice', `${fmt(voiceMin)} min`],
    ];
    const colW = (right - x0) / 3;
    stats.forEach(([k, v], i) => {
      const x = x0 + i * colW;
      if (i) vrule(ctx, x - 14, 250, 276);
      tag(ctx, k, x, 255, { size: 11, spacing: 2 });
      txt(ctx, v, x, 281, { size: 20, weight: 'semi' });
    });
    return canvas.toBuffer('image/png');
  }

  async function welcome({ name, avatarUrl, server, count }) {
    if (!available()) return null;
    const W = 1000;
    const H = 360;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);
    avatar(ctx, await loadAvatar(avatarUrl), name, 50, 50, 260);

    const x0 = 350;
    tag(ctx, 'Hoş geldin', x0, 96, { size: 14, spacing: 5, locale: 'tr-TR' });
    const n = fit(ctx, name, { size: 76, max: W - x0 - 50, min: 32, spacing: -2, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, x0, 96 + 22 + n.size * 0.82, { size: n.size, spacing: -2 });
    rule(ctx, x0, 250, W - 50, MID);
    const s = fit(ctx, server, { size: 24, max: W - x0 - 50 - 170, min: 14, weight: 'semi', upper: true, spacing: 1, locale: 'tr-TR' });
    txt(ctx, s.text, x0, 292, { size: s.size, weight: 'semi', color: MUTED, spacing: 1 });
    chip(ctx, `Üye #${fmt(count)}`, W - 50 - 150, 268, 150, 34, { locale: 'tr-TR' });
    return canvas.toBuffer('image/png');
  }

  const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];

  async function profile({ name, avatarUrl, games }) {
    if (!available()) return null;
    const W = 1000;
    const H = games.length ? 420 : 200;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);

    avatar(ctx, await loadAvatar(avatarUrl), name, 40, 36, 96);
    tag(ctx, '5v5 profile', 160, 64);
    const n = fit(ctx, name, { size: 40, max: W - 160 - 40, min: 22, spacing: -1, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, 160, 70 + n.size * 0.95, { size: n.size, spacing: -1 });

    if (!games.length) {
      txt(ctx, 'No matches played yet.', 160, 150, { size: 20, weight: 'regular', color: MUTED });
      return canvas.toBuffer('image/png');
    }

    rule(ctx, 40, 168, W - 40);
    const cols = games.length;
    const colW = (W - 80) / Math.min(3, cols);
    games.slice(0, 3).forEach((g, i) => {
      const x = 40 + i * colW;
      const pad = i === 0 ? 0 : 28;
      const cx = x + pad;
      if (i) vrule(ctx, x, 168, H - 40);
      tag(ctx, g.name, cx, 202);

      // kademe: kare rakam + ad
      ctx.fillStyle = WHITE;
      ctx.fillRect(cx, 218, 40, 40);
      txt(ctx, g.tier.label ? String(g.tier.level) : ROMAN[g.tier.level - 1] ?? g.tier.name[0], cx + 20, 245, { size: 20, color: INK, align: 'center' });
      txt(ctx, g.tier.label ?? g.tier.name, cx + 54, 246, { size: 26, spacing: -0.5, upper: true });

      const ew = txt(ctx, fmt(g.elo), cx, 316, { size: 62, spacing: -2 });
      tag(ctx, 'ELO', cx + ew + 10, 316, { size: 12 });

      const total = g.wins + g.losses;
      const rate = total ? g.wins / total : 0;
      txt(ctx, `${g.wins}W  ${g.losses}L`, cx, 350, { size: 20, weight: 'semi' });
      txt(ctx, `${Math.round(rate * 100)}%`, x + colW - 28, 350, { size: 20, weight: 'semi', align: 'right' });
      bar(ctx, cx, 362, colW - pad - 28, rate, 6);

      // form: W dolu kare, L içi boş kare
      const dots = g.form.slice(-5);
      dots.forEach((raw, di) => {
        const r = raw === 'G' ? 'W' : raw === 'M' ? 'L' : raw;
        const dx = x + colW - 28 - (dots.length - di) * 26 + 6;
        if (r === 'W') {
          ctx.fillStyle = WHITE;
          ctx.fillRect(dx, 376, 20, 20);
          txt(ctx, 'W', dx + 10, 391, { size: 12, color: INK, align: 'center' });
        } else {
          ctx.strokeStyle = MID;
          ctx.lineWidth = 1.5;
          ctx.strokeRect(dx + 0.75, 376.75, 18.5, 18.5);
          txt(ctx, 'L', dx + 10, 391, { size: 12, color: MUTED, align: 'center' });
        }
      });
      tag(ctx, 'Form', cx, 391, { size: 11, spacing: 2 });
    });
    return canvas.toBuffer('image/png');
  }

  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    if (!available()) return null;
    const W = 900;
    const ROW = 64;
    const HEAD = 130;
    const H = HEAD + rows.length * ROW + 34;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);

    tag(ctx, category, 40, 56);
    const t = fit(ctx, title, { size: 44, max: W - 80 - (pages > 1 ? 120 : 0), min: 24, spacing: -1, upper: true });
    txt(ctx, t.text, 40, 56 + 14 + t.size * 0.8, { size: t.size, spacing: -1 });
    if (pages > 1) tag(ctx, `Page ${page}/${pages}`, W - 40, 56, { align: 'right' });

    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    rows.forEach((row, i) => {
      const y = HEAD + i * ROW;
      const first = row.rank === 1;
      if (first) {
        ctx.fillStyle = WHITE;
        ctx.fillRect(40, y, W - 80, ROW);
      } else {
        rule(ctx, 40, y, W - 40);
      }
      const ink = first ? INK : TEXT;
      const soft = first ? shade(ACCENT, -0.6) : MUTED;
      txt(ctx, String(row.rank).padStart(2, '0'), 58, y + 40, { size: 26, color: first ? INK : MUTED, spacing: -1 });
      // avatar
      if (avatars[i]) {
        ctx.drawImage(avatars[i], 118, y + 12, 40, 40);
      } else {
        ctx.fillStyle = first ? INK : MID;
        ctx.fillRect(118, y + 12, 40, 40);
        txt(ctx, (row.name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), 138, y + 40, { size: 20, color: first ? WHITE : TEXT, align: 'center' });
      }
      const nm = fit(ctx, row.name, { size: 22, max: 400, min: 14, weight: 'semi', upper: true, spacing: 0.5, locale: 'tr-TR' });
      txt(ctx, nm.text, 176, row.sub ? y + 30 : y + 40, { size: nm.size, weight: 'semi', color: ink, spacing: 0.5 });
      if (row.sub) txt(ctx, row.sub, 176, y + 50, { size: 14, weight: 'regular', color: soft });
      const uw = row.unit ? tag(ctx, row.unit, W - 58, y + 38, { align: 'right', size: 11, color: soft, spacing: 2 }) : 0;
      txt(ctx, row.main, W - 58 - (uw ? uw + 10 : 0), y + 42, { size: 32, color: ink, align: 'right', spacing: -1 });
    });
    rule(ctx, 40, HEAD + rows.length * ROW, W - 40);
    return canvas.toBuffer('image/png');
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    if (!available()) return null;
    const W = 1000;
    const rows = Math.max(teams.A.length, teams.B.length);
    const ROW = 62;
    const HEAD = 176;
    const H = HEAD + 52 + rows * ROW + 40;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);

    tag(ctx, category, 48, 56);
    const t = fit(ctx, title, { size: 52, max: W - 96, min: 26, spacing: -1.5, upper: true });
    txt(ctx, t.text, 48, 56 + 16 + t.size * 0.82, { size: t.size, spacing: -1.5 });
    if (subtitle) txt(ctx, subtitle, 48, 150, { size: 18, weight: 'regular', color: MUTED });

    const gap = 28;
    const colW = (W - 96 - gap) / 2;
    for (const [i, key] of ['A', 'B'].entries()) {
      const x = 48 + i * (colW + gap);
      const won = phase === 'result' && winner === key;
      const filled = phase === 'start' ? key === 'A' : won;
      // başlık şeridi
      if (filled) {
        ctx.fillStyle = WHITE;
        ctx.fillRect(x, HEAD, colW, 44);
      } else {
        ctx.strokeStyle = MID;
        ctx.lineWidth = 1.5;
        ctx.strokeRect(x + 0.75, HEAD + 0.75, colW - 1.5, 42.5);
      }
      txt(ctx, `Team ${key}`, x + 18, HEAD + 29, { size: 14, weight: 'semi', color: filled ? INK : TEXT, spacing: 3, upper: true });
      if (won) txt(ctx, 'Winner', x + colW - 18, HEAD + 29, { size: 12, weight: 'semi', color: INK, spacing: 3, upper: true, align: 'right' });

      const avatars = await Promise.all(teams[key].map((p) => loadAvatar(p.avatarUrl)));
      teams[key].forEach((p, r) => {
        const y = HEAD + 44 + r * ROW;
        rule(ctx, x, y + ROW, x + colW);
        if (avatars[r]) ctx.drawImage(avatars[r], x + 12, y + 13, 36, 36);
        else {
          ctx.fillStyle = MID;
          ctx.fillRect(x + 12, y + 13, 36, 36);
          txt(ctx, (p.name?.[0] ?? '?').toLocaleUpperCase('tr-TR'), x + 30, y + 38, { size: 18, color: TEXT, align: 'center' });
        }
        const nm = fit(ctx, p.name, { size: 20, max: colW - 60 - 130, min: 13, weight: 'semi', upper: true, spacing: 0.5, locale: 'tr-TR' });
        txt(ctx, nm.text, x + 62, y + 38, { size: nm.size, weight: 'semi', spacing: 0.5 });
        if (phase === 'start') {
          if (p.role) txt(ctx, p.role, x + colW - 14, y + 29, { size: 16, weight: 'semi', align: 'right', spacing: 1, upper: true });
          txt(ctx, `${fmt(p.elo)} ELO`, x + colW - 14, p.role ? y + 48 : y + 38, { size: 13, weight: 'regular', color: MUTED, align: 'right' });
        } else {
          txt(ctx, `${p.delta >= 0 ? '+' : '−'}${Math.abs(p.delta)}`, x + colW - 14, y + 31, { size: 24, color: p.delta >= 0 ? WHITE : MUTED, align: 'right', spacing: -0.5 });
          txt(ctx, `${fmt(p.elo)} ELO`, x + colW - 14, y + 50, { size: 13, weight: 'regular', color: MUTED, align: 'right' });
        }
      });
    }
    return canvas.toBuffer('image/png');
  }

  async function levelUp({ name, avatarUrl, level, reward }) {
    if (!available()) return null;
    const W = 760;
    const H = 220;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);
    avatar(ctx, await loadAvatar(avatarUrl), name, 30, 30, 160);
    tag(ctx, 'Level up', 220, 62, { size: 13 });
    const n = fit(ctx, name, { size: 38, max: 300, min: 20, spacing: -1, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, 220, 62 + 12 + n.size * 0.85, { size: n.size, spacing: -1 });
    const r = reward ? fit(ctx, `New role: ${reward}`, { size: 17, max: 300, min: 12, weight: 'regular' }) : { text: 'Keep going!', size: 17 };
    txt(ctx, r.text, 220, 168, { size: r.size, weight: 'regular', color: MUTED });
    vrule(ctx, 548, 30, H - 30);
    tag(ctx, 'Level', W - 40, 64, { align: 'right' });
    txt(ctx, String(level), W - 40, 172, { size: String(level).length > 2 ? 78 : 104, spacing: -4, align: 'right' });
    return canvas.toBuffer('image/png');
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    if (!available()) return null;
    const W = 760;
    const H = 260;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);
    avatar(ctx, await loadAvatar(avatarUrl), name, 30, 30, 200);
    tag(ctx, 'Wallet', 262, 62, { size: 13 });
    const n = fit(ctx, name, { size: 32, max: W - 262 - 40, min: 18, spacing: -1, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, 262, 62 + 10 + n.size * 0.85, { size: n.size, spacing: -1 });
    const bw = txt(ctx, fmt(balance), 262, 176, { size: 64, spacing: -2 });
    tag(ctx, currency, 262 + bw + 12, 176, { size: 13 });
    rule(ctx, 262, 198, W - 40);
    const parts = [`Rank #${position}`, streak > 0 ? `Daily streak ${streak} ${streak === 1 ? 'day' : 'days'}` : null].filter(Boolean);
    txt(ctx, parts.join('   /   '), 262, 226, { size: 16, weight: 'regular', color: MUTED });
    return canvas.toBuffer('image/png');
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    if (!available()) return null;
    const W = 900;
    const H = 330;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);
    avatar(ctx, null, name, 40, 40, 250);

    const x0 = 330;
    tag(ctx, style, x0, 62, { locale: 'tr-TR' });
    const n = fit(ctx, name, { size: 56, max: W - x0 - 40, min: 24, spacing: -2, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, x0, 62 + 14 + n.size * 0.82, { size: n.size, spacing: -2 });

    tag(ctx, 'Yakınlık', x0, 168, { size: 12, locale: 'tr-TR' });
    txt(ctx, stage, x0 + 100, 169, { size: 22, weight: 'semi', upper: true, spacing: 1, locale: 'tr-TR' });
    const ratio = to === null ? 1 : (closeness - from) / (to - from);
    bar(ctx, x0, 190, W - x0 - 40, ratio, 8);
    txt(ctx, to === null ? `${fmt(closeness)} puan  ·  en yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, x0, 228, { size: 16, weight: 'regular', color: MUTED });

    rule(ctx, x0, 252, W - 40);
    const stats = [
      ['Birlikte', `${days} gün`],
      ['Seri', `${streak} gün`],
      ['Mesaj', fmt(messages)],
      ['Hafıza', hasNotes ? 'Var' : 'Yok'],
    ];
    const colW = (W - 40 - x0) / stats.length;
    stats.forEach(([k, v], i) => {
      const x = x0 + i * colW;
      if (i) vrule(ctx, x - 12, 266, 306);
      tag(ctx, k, x, 276, { size: 10, spacing: 2, locale: 'tr-TR' });
      txt(ctx, v, x, 300, { size: 18, weight: 'semi' });
    });
    return canvas.toBuffer('image/png');
  }

  const bannerCache = new Map();

  /** Panel başlık görseli: büyük harfli başlık, sağda silik dev "hayalet" yazı. */
  function banner({ category, title, subtitle, split, locale = 'en-US' }) {
    if (!available()) return null;
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const W = 900;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    frame(ctx, W, H);

    // sağda hayalet kategori yazısı
    ctx.save();
    ctx.beginPath();
    ctx.rect(1, 1, W - 2, H - 2);
    ctx.clip();
    const ghost = String(category).toLocaleUpperCase(locale);
    txt(ctx, ghost, W - 20, 204, { size: ghost.length > 4 ? 120 : 190, color: shade(ACCENT, -0.86), align: 'right', spacing: -6 });
    ctx.restore();

    tag(ctx, category, 48, 64, { locale });
    const t = fit(ctx, title, { size: 60, max: W - 96, min: 28, spacing: -2, upper: true, locale });
    txt(ctx, t.text, 48, 64 + 18 + t.size * 0.82, { size: t.size, spacing: -2, locale });
    ctx.fillStyle = WHITE;
    ctx.fillRect(48, 168, split ? 120 : 64, 4);
    if (split) {
      ctx.fillStyle = MID;
      ctx.fillRect(176, 168, 64, 4);
    }
    if (subtitle) txt(ctx, subtitle, 48, 206, { size: 18, weight: 'regular', color: MUTED });
    const png = canvas.toBuffer('image/png');
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: kare çerçeve + içinde dolu elmas. */
  function logo(size = 512) {
    if (!available()) return null;
    const canvas = canvasLib.createCanvas(size, size);
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, size, size);
    const c = size / 2;
    const outer = size * 0.58;
    ctx.strokeStyle = WHITE;
    ctx.lineWidth = size * 0.045;
    ctx.strokeRect(c - outer / 2, c - outer / 2, outer, outer);
    ctx.fillStyle = WHITE;
    const d = size * 0.2;
    ctx.beginPath();
    ctx.moveTo(c, c - d);
    ctx.lineTo(c + d, c);
    ctx.lineTo(c, c + d);
    ctx.lineTo(c - d, c);
    ctx.closePath();
    ctx.fill();
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    if (!available()) return null;
    const W = 680;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, W, H);
    // sağda dev, silik çerçeve + elmas
    ctx.strokeStyle = shade(ACCENT, -0.78);
    ctx.lineWidth = 14;
    ctx.strokeRect(W - 222, 40, 170, 170);
    ctx.fillStyle = shade(ACCENT, -0.6);
    ctx.beginPath();
    ctx.moveTo(W - 137, 80);
    ctx.lineTo(W - 97, 125);
    ctx.lineTo(W - 137, 170);
    ctx.lineTo(W - 177, 125);
    ctx.closePath();
    ctx.fill();
    tag(ctx, 'Topluluk botu', 48, 84, { locale: 'tr-TR', size: 12 });
    const n = fit(ctx, name, { size: 56, max: 340, min: 26, spacing: -2, upper: true, locale: 'tr-TR' });
    txt(ctx, n.text, 48, 84 + 16 + n.size * 0.82, { size: n.size, spacing: -2 });
    ctx.fillStyle = WHITE;
    ctx.fillRect(48, 178, 56, 4);
    const t = fit(ctx, tagline, { size: 16, max: 340, min: 11, weight: 'regular' });
    txt(ctx, t.text, 48, 210, { size: t.size, weight: 'regular', color: MUTED });
    return canvas.toBuffer('image/png');
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
