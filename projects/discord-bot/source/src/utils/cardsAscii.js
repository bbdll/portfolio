/**
 * "ASCII" görsel stili (BRAND_STYLE=ascii, varsayılan): kartın tamamı renkli ASCII. Önce renkli bir sahne çizilir (avatarın tonlarında
 * akan arka plan, yuvarlak portre, büyük yazı, küre), sonra her 5 px'lik hücre parlaklığına göre bir karaktere, rengine göre bir renge
 * çevrilir. Okunacak küçük bilgiler JetBrains Mono ile üstte. Motor: term.js. Hoş geldin kartı asciiWelcome.js'te.
 */
const { brand } = require('../config');

module.exports = (core) => {
  const { canvasLib, loadAvatar, fmt, available } = core;
  if (!available()) return {};
  const T = require('./term')(core);
  const MUTED = 0.6;
  const low = (s) => String(s).toLocaleLowerCase('tr-TR');

  /** Büyük yazı; bölgeye okunur boyutta sığmazsa kalın normal yazıya düşer. */
  function big(S, x, y, w, h, str, o = {}) {
    if (!S.big(x, y, w, h, str, o)) S.text(o.align === 'center' ? x + Math.floor(w / 2) : x, y + Math.floor(h / 2), str, { bold: true, max: w, align: o.align ?? 'left' });
  }

  /* ------------------------------------- kartlar ------------------------------------- */

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const img = await loadAvatar(avatarUrl);
    const S = T.screen(92, 16, { seed: T.hash(name), img });
    S.text(3, 1, '> rank', { tone: 0.7 });
    S.text(88, 1, `#${fmt(position)}`, { accent: true, align: 'right' });
    S.portrait(3, 2, 26, 12, img);

    const x0 = 32;
    big(S, x0, 2, 42, 5, name);
    S.text(88, 3, 'level', { tone: MUTED, align: 'right' });
    big(S, 76, 4, 13, 3, String(level), { align: 'right', minPx: 30 });

    S.bar(x0, 8, 57, need ? xp / need : 0);
    S.text(x0, 9, `${fmt(xp)} / ${fmt(need)} xp`, { tone: 0.8 });
    [
      ['total xp', fmt(totalXp)],
      ['messages', fmt(messages)],
      ['voice', `${fmt(voiceMin)} min`],
    ].forEach(([k, v], i) => {
      S.text(x0 + i * 19, 11, k, { tone: MUTED });
      S.text(x0 + i * 19, 12, v, { bold: true, max: 17 });
    });
    return S.png();
  }

  async function profile({ name, avatarUrl, games }) {
    const shown = games.slice(0, 3);
    const rows = shown.length ? 10 + shown.length * 4 : 11;
    const img = await loadAvatar(avatarUrl);
    const S = T.screen(92, rows, { seed: T.hash(name), img });
    S.text(3, 1, '> 5v5 profile', { tone: 0.7 });
    S.portrait(3, 2, 16, 7, img);
    big(S, 22, 2, 67, 4, name);
    S.text(22, 7, shown.length ? 'match record' : 'no matches played yet.', { tone: MUTED });

    shown.forEach((gm, i) => {
      const y = 9 + i * 4;
      S.text(3, y + 1, gm.name, { bold: true, max: 19 });
      S.text(3, y + 2, low(gm.tier.label ?? gm.tier.name), { tone: MUTED, max: 19 });
      S.text(26, y + 1, 'elo', { tone: MUTED });
      S.text(26, y + 2, fmt(gm.elo), { bold: true });
      const total = gm.wins + gm.losses;
      S.text(42, y + 1, 'record', { tone: MUTED });
      S.text(42, y + 2, `${gm.wins}W ${gm.losses}L`, { bold: true });
      S.text(42, y + 3, `${total ? Math.round((gm.wins / total) * 100) : 0}% win rate`, { tone: MUTED });
      S.text(88, y + 1, 'last 5', { tone: MUTED, align: 'right' });
      const form = (gm.form ?? []).slice(-5);
      if (form.length) form.forEach((r, k) => S.put(88 - (form.length - 1 - k) * 2, y + 2, r === 'W' ? '█' : '░', r === 'W' ? { accent: true } : { tone: 0.5 }));
      else S.text(88, y + 2, '—', { align: 'right', tone: MUTED });
    });
    return S.png();
  }

  async function leaderboard({ category, title, rows: list, page = 1, pages = 1 }) {
    const rows = list.length ? 8 + list.length * 2 : 10;
    const avatars = await Promise.all(list.map((r) => loadAvatar(r.avatarUrl)));
    const S = T.screen(84, rows, { seed: T.hash(title), img: avatars[0] ?? null });
    S.text(3, 1, `> ${low(category)}`, { tone: 0.7 });
    if (pages > 1) S.text(80, 1, `${page}/${pages}`, { accent: true, align: 'right' });
    big(S, 3, 2, 78, 4, title, { minPx: 30 });
    if (!list.length) {
      S.text(3, 7, 'no entries yet.', { tone: MUTED });
      return S.png();
    }
    list.forEach((row, i) => {
      const y = 7 + i * 2;
      const first = row.rank === 1;
      S.text(3, y, first ? '>' : String(row.rank).padStart(2, '0'), first ? { accent: true, bold: true } : { tone: MUTED });
      S.portrait(7, y, 5, 2, avatars[i]);
      S.text(14, y, row.name, { bold: true, max: 40 });
      if (row.sub) S.text(14, y + 1, row.sub, { tone: MUTED, max: 40 });
      S.text(80, y, row.main, { bold: true, align: 'right', max: 24, accent: first });
      if (row.unit) S.text(80, y + 1, low(row.unit), { tone: MUTED, align: 'right' });
    });
    return S.png();
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const n = Math.max(teams.A.length, teams.B.length);
    const listBottom = 10 + n * 2;
    const rows = listBottom + 4;
    const avA = await Promise.all(teams.A.map((p) => loadAvatar(p.avatarUrl)));
    const avB = await Promise.all(teams.B.map((p) => loadAvatar(p.avatarUrl)));
    const S = T.screen(100, rows, { seed: T.hash(title), img: (winner === 'B' ? avB[0] : avA[0]) ?? null });
    S.text(3, 1, `> ${low(category)}`, { tone: 0.7 });
    big(S, 3, 2, 94, 4, title, { minPx: 30 });
    if (subtitle) S.text(3, 6, subtitle, { tone: MUTED, max: 94 });

    for (const [i, key] of ['A', 'B'].entries()) {
      const x = i ? 52 : 3;
      const won = phase === 'result' && winner === key;
      const lost = phase === 'result' && winner && !won;
      S.text(x, 8, `team ${low(key)}`, { bold: true, tone: lost ? MUTED : 1 });
      if (won) S.text(x + 44, 8, 'winner', { accent: true, align: 'right' });
      const avatars = i ? avB : avA;
      teams[key].forEach((p, r) => {
        const y = 10 + r * 2;
        S.portrait(x, y, 5, 2, avatars[r]);
        S.text(x + 7, y, p.name, { bold: true, max: 24, tone: lost ? MUTED : 1 });
        if (phase === 'start' && p.role) S.text(x + 7, y + 1, low(p.role), { tone: MUTED });
        if (phase === 'start') S.text(x + 44, y, fmt(p.elo), { align: 'right' });
        else {
          S.text(x + 36, y, fmt(p.elo), { tone: MUTED, align: 'right' });
          S.text(x + 44, y, `${p.delta >= 0 ? '+' : '-'}${Math.abs(p.delta)}`, p.delta >= 0 ? { bold: true, accent: true, align: 'right' } : { tone: MUTED, align: 'right' });
        }
      });
    }
    if (phase === 'start') S.text(50, 10 + n - 1, 'vs', { tone: MUTED, align: 'center' });

    const msg = phase === 'start' ? 'maç başladı.' : winner ? `team ${low(winner)} kazandı.` : 'maç bitti.';
    S.text(3, listBottom + 1, `> ${msg}`, { bold: true });
    S.put(3 + [...`> ${msg}`].length + 1, listBottom + 1, '█', { accent: true });
    return S.png();
  }

  /** Level up: kesintisiz döngülü GIF (BRAND_ANIMATED=false: PNG). */
  async function levelUp({ name, avatarUrl, level, reward }) {
    const img = await loadAvatar(avatarUrl);
    const S = T.screen(84, 14, { seed: T.hash(name), img });
    S.text(3, 1, '> level up', { tone: 0.7 });
    S.portrait(3, 2, 22, 10, img);
    const x0 = 28;
    S.text(x0, 3, 'seviye atladı', { tone: MUTED });
    big(S, x0, 4, 34, 4, name);
    if (reward) S.text(x0, 9, `yeni rol: ${reward}`, { tone: 0.85, max: 34 });
    S.text(74, 3, 'level', { tone: MUTED, align: 'center' });
    big(S, 66, 4, 16, 6, String(level), { align: 'center', minPx: 30 });
    return brand.animated ? S.gif() : S.png();
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const img = await loadAvatar(avatarUrl);
    const S = T.screen(84, 13, { seed: T.hash(name), img });
    S.text(3, 1, '> wallet', { tone: 0.7 });
    S.text(80, 1, `rank #${fmt(position)}`, { accent: true, align: 'right' });
    S.portrait(3, 2, 20, 9, img);
    const x0 = 26;
    S.text(x0, 3, name, { bold: true, max: 55 });
    big(S, x0, 4, 55, 5, fmt(balance), { minPx: 30 });
    S.text(x0, 10, streak > 0 ? `${low(currency)} · ${streak} day streak` : low(currency), { tone: MUTED });
    return S.png();
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const S = T.screen(88, 16, { seed: T.hash(name) });
    S.text(3, 1, '> durum', { tone: 0.7 });
    S.text(84, 1, low(stage), { accent: true, align: 'right' });
    S.portrait(3, 2, 26, 12, null);
    const x0 = 32;
    const w = 88 - x0 - 3;
    S.text(x0, 2, low(style), { tone: MUTED, max: w });
    big(S, x0, 3, w, 4, name);
    S.text(x0, 8, 'yakınlık', { tone: MUTED });
    S.text(x0 + 10, 8, low(stage), { bold: true, max: w - 10 });
    S.bar(x0, 9, w, to === null ? 1 : (closeness - from) / (to - from));
    S.text(x0, 10, to === null ? `${fmt(closeness)} puan · en yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, { tone: MUTED });
    [
      ['birlikte', `${days} gün`],
      ['seri', `${streak} gün`],
      ['mesaj', fmt(messages)],
      ['not', hasNotes ? 'var' : 'yok'],
    ].forEach(([k, v], i) => {
      S.text(x0 + i * 13, 12, k, { tone: MUTED });
      S.text(x0 + i * 13, 13, v, { bold: true, max: 12 });
    });
    return S.png();
  }

  const bannerCache = new Map();

  /** Panel başlığı: büyük başlık ve sağda ASCII küre (takım panellerinde iki küre). */
  function banner({ category, title, subtitle, split, locale }) {
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const S = T.screen(108, 13, { seed: T.hash(title) });
    S.text(3, 1, `> ${low(category)}`, { tone: 0.7 });
    big(S, 3, 3, 62, 5, title, { minPx: 30 });
    if (subtitle) S.text(3, 9, low(subtitle), { tone: 0.75, max: 62 });
    if (split) {
      S.sphere(68, 1, 19, 11);
      S.sphere(87, 1, 19, 11, { hueShift: 2.1 });
    } else S.sphere(74, 1, 30, 11);
    const png = S.png();
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: renkli ASCII zemin üzerinde karakterlerden oluşan terminal imleci `>_`. */
  function logo(size = 512) {
    const S = T.screen(61, 28, { seed: 3 });
    S.big(4, 4, 53, 20, '>_', { align: 'center', minPx: 10, maxPx: 360, font: '"JetBrains Mono Bold"' });
    const canvas = canvasLib.createCanvas(size, size);
    const ctx = canvas.getContext('2d');
    ctx.scale(size / S.W, size / S.W);
    S.render(ctx, 0.15);
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    const S = T.screen(81, 13, { seed: T.hash(name) });
    big(S, 3, 3, 50, 5, name, { minPx: 30 });
    const parts = String(tagline)
      .split(/\s*[•·|]\s*/)
      .filter(Boolean)
      .slice(0, 4)
      .map(low)
      .join(' · ');
    S.text(3, 9, parts, { tone: 0.75, max: 52 });
    S.sphere(56, 1, 22, 11);
    return S.png();
  }

  return { rank, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
