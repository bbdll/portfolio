/**
 * "E-boy" görsel stili: siyah zemin üzerinde siyah-beyaz zine / çıkartma (sticker) estetiği.
 *
 * Kompozisyon katmanları (arkadan öne): fotokopi tozu ve köşede yarım ton (halftone) noktaları, devasa soluk blackletter filigran,
 * köşeden geçen dama bant, portrenin arkasında çizgili şerit (çizgili uzun kollu), hafif eğik çıkartma portre (yarım ton baskı),
 * bant parçaları, kalpler, parıltılar ve tırtıklı seviye çıkartması. Yazılar: isimler ve sayılar Anton (riso baskı kayması gibi
 * ofset çizgili), etiketler Press Start 2P, büyük başlıklar küçük harf blackletter (Pirata One).
 *
 * Pixel yazı ve blackletter Türkçe harfleri (İ, Ğ, Ş...) bozuk çizdiği için bu stilde tüm metin ASCII'ye çevrilir.
 * cards.js içinden çekirdek yardımcılarla çağrılır ve diğer stillerle aynı API'yi sunar.
 */
const path = require('node:path');

module.exports = (core) => {
  const { canvasLib, make, loadAvatar, fmt, shade, ACCENT, BG, available } = core;
  if (!available()) return {};

  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PressStart2P-Regular.ttf'), 'Press Start 2P');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PirataOne-Regular.ttf'), 'Pirata One');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Anton-Regular.ttf'), 'Anton');

  const FONT = {
    anton: '"Anton"',
    black: '"Inter ExtraBold"',
    semi: '"Inter SemiBold"',
    gothic: '"Pirata One"',
    px: '"Press Start 2P"',
  };

  const hexToRgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const alpha = (hex, a) => {
    const [r, g, b] = hexToRgb(hex);
    return `rgba(${r},${g},${b},${a})`;
  };

  const WHITE = ACCENT;
  const INK = BG;
  const TEXT = '#f2f3f5';
  const MUTED = '#8f8f8f';
  const DIM = shade(ACCENT, -0.72);
  const FAINT = shade(ACCENT, -0.9);
  const clamp01 = (n) => Math.max(0, Math.min(1, n));

  /* ------------------------------- temel yardımcılar ------------------------------- */

  // İ→I, Ğ→G, Ş→S, ı→i...: pixel ve blackletter fontlarda bozuk glif çıkmasın diye tüm metin ASCII'ye çevrilir.
  const TR = { İ: 'I', ı: 'i', Ğ: 'G', ğ: 'g', Ş: 'S', ş: 's', Ç: 'C', ç: 'c', Ö: 'O', ö: 'o', Ü: 'U', ü: 'u' };
  const ascii = (s) => String(s).replace(/[İıĞğŞşÇçÖöÜü]/g, (c) => TR[c]);
  const up = (s) => ascii(s).toLocaleUpperCase('en-US');

  // Sabit tohumlu rastgele: aynı görsel her zaman aynı doku/eğimi alır.
  const rng = (seed) => () => {
    seed = (seed * 1664525 + 1013904223) % 4294967296;
    return seed / 4294967296;
  };

  function setFont(ctx, font, size, spacing = 0) {
    ctx.font = `${size}px ${FONT[font]}`;
    ctx.letterSpacing = `${spacing}px`;
  }

  /** Metin çizer, genişliği döner. skew: sahte italik (0.2 gibi). */
  function txt(ctx, value, x, y, { font = 'black', size = 16, color = TEXT, align = 'left', spacing = 0, upper = false, skew = 0 } = {}) {
    const v = upper ? up(value) : ascii(value);
    setFont(ctx, font, size, spacing);
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = color;
    const w = ctx.measureText(v).width;
    if (skew) {
      ctx.save();
      ctx.translate(x, y);
      ctx.transform(1, 0, -skew, 1, 0, 0);
      ctx.fillText(v, 0, 0);
      ctx.restore();
    } else {
      ctx.fillText(v, x, y);
    }
    ctx.letterSpacing = '0px';
    return w;
  }

  function width(ctx, value, font, size, spacing = 0) {
    setFont(ctx, font, size, spacing);
    const w = ctx.measureText(ascii(value)).width;
    ctx.letterSpacing = '0px';
    return w;
  }

  /** Genişliğe sığacak şekilde küçültür; gerekirse "…" ile keser. */
  function fit(ctx, value, { font, size, max, min = 12, spacing = 0, upper = false }) {
    let v = upper ? up(value) : ascii(value);
    let s = size;
    while (width(ctx, v, font, s, spacing) > max && s > min) s -= 1;
    while (v.length > 1 && width(ctx, v, font, s, spacing) > max) v = `${v.slice(0, -2)}…`;
    return { text: v, size: s };
  }

  function wrap(ctx, value, font, size, max) {
    const lines = [];
    let line = '';
    for (const word of ascii(value).split(/\s+/)) {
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

  /**
   * Riso baskı yazısı: Anton büyük harf; altında sağ-alta kaymış ince çizgi kopyası (baskı kayması). Genişliği döner.
   * Değer önceden fit() ile sığdırılmış olmalı.
   */
  function riso(ctx, value, x, y, { size, align = 'left', spacing = 0.5, color = TEXT, echo = true } = {}) {
    const v = up(value);
    setFont(ctx, 'anton', size, spacing);
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    const w = ctx.measureText(v).width;
    if (echo) {
      const off = Math.max(2, size * 0.055);
      ctx.strokeStyle = alpha(ACCENT, 0.42);
      ctx.lineWidth = Math.max(0.9, size * 0.022);
      ctx.lineJoin = 'round';
      ctx.strokeText(v, x + off, y + off);
    }
    ctx.fillStyle = color;
    ctx.fillText(v, x, y);
    ctx.letterSpacing = '0px';
    return w;
  }

  // Blackletter büyük harfleri (D, V, U, H...) birbirine benzer, rakamları zor okunur. Yalnızca harften oluşan başlıklar
  // küçük harf blackletter ile yazılır; rakamlı/işaretli başlıklar riso Anton olur.
  const GOTHIC_SAFE = /^[A-Za-z !?'.&-]+$/;

  /** Büyük başlık. size blackletter ölçüsüdür. { w, size } döner. */
  function hero(ctx, value, x, y, { size, max, min = 24, color = TEXT } = {}) {
    const v = ascii(value);
    if (GOTHIC_SAFE.test(v)) {
      const f = fit(ctx, v.toLowerCase(), { font: 'gothic', size, max, min });
      return { w: txt(ctx, f.text, x, y, { font: 'gothic', size: f.size, color }), size: f.size };
    }
    const f = fit(ctx, v, { font: 'anton', size: Math.round(size * 0.62), max, min: Math.round(min * 0.6), upper: true, spacing: 0.5 });
    return { w: riso(ctx, f.text, x, y, { size: f.size, color }), size: f.size };
  }

  /* ----------------------------------- zemin ----------------------------------- */

  /**
   * Siyah zemin + fotokopi tozu + birkaç çizik + (isteğe bağlı) köşede yarım ton noktaları. Çok hafif tutulur; zemin siyah kalmalı.
   * dots: 'br' | 'bl' | 'tr' | null
   */
  function paper(ctx, w, h, seed = 5, { dots = 'br' } = {}) {
    ctx.fillStyle = BG;
    ctx.fillRect(0, 0, w, h);
    const rand = rng(seed + w * 3 + h);
    ctx.fillStyle = 'rgba(255,255,255,0.06)';
    const n = Math.floor((w * h) / 150);
    for (let i = 0; i < n; i++) ctx.fillRect(rand() * w, rand() * h, rand() < 0.12 ? 2 : 1, 1);
    ctx.strokeStyle = 'rgba(255,255,255,0.06)';
    ctx.lineWidth = 0.8;
    for (let i = 0; i < 4; i++) {
      const x = rand() * w;
      const y = rand() * h;
      const len = 30 + rand() * 80;
      const a = -0.5 + rand();
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + Math.cos(a) * len, y + Math.sin(a) * len);
      ctx.stroke();
    }
    if (dots) {
      // Yarım ton: köşeden uzaklaştıkça küçülen nokta ızgarası (baskı dokusu).
      const ox = dots.includes('r') ? w : 0;
      const oy = dots.includes('b') ? h : 0;
      const R = Math.min(w, h) * 0.95;
      const step = 7;
      ctx.fillStyle = alpha(ACCENT, 0.13);
      for (let y = 0; y <= h; y += step) {
        for (let x = (y / step) % 2 ? step / 2 : 0; x <= w; x += step) {
          const t = 1 - Math.hypot(x - ox, y - oy) / R;
          if (t <= 0.04) continue;
          ctx.beginPath();
          ctx.arc(x, y, step * 0.42 * t, 0, Math.PI * 2);
          ctx.fill();
        }
      }
    }
  }

  /** Devasa soluk blackletter kelime (zeminin arkasında, kenardan taşabilir). */
  function watermark(ctx, word, x, y, size, angle = -0.05) {
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(angle);
    setFont(ctx, 'gothic', size);
    ctx.textAlign = 'left';
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = alpha(ACCENT, 0.055);
    ctx.fillText(ascii(word).toLowerCase(), 0, 0);
    ctx.restore();
  }

  /** Dama (checkerboard) dolgu. */
  function checker(ctx, x, y, w, h, size = 6) {
    ctx.fillStyle = WHITE;
    for (let j = 0; j * size < h; j++) {
      for (let i = 0; i * size < w; i++) {
        if ((i + j) % 2 === 0) ctx.fillRect(x + i * size, y + j * size, Math.min(size, w - i * size), Math.min(size, h - j * size));
      }
    }
  }

  /** Köşeden çapraz geçen bant: dama ya da çizgili. corner: 'tr' | 'bl' | 'tl' | 'br'. */
  function cornerTape(ctx, w, h, { corner = 'tr', kind = 'checker', band = 28, inset = 50 } = {}) {
    const cx = corner.includes('r') ? w - inset : inset;
    const cy = corner.includes('b') ? h - inset : inset;
    const angle = corner === 'tr' || corner === 'bl' ? Math.PI / 4 : -Math.PI / 4;
    const len = inset * 4;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle);
    ctx.beginPath();
    ctx.rect(-len / 2, -band / 2, len, band);
    ctx.clip();
    ctx.fillStyle = INK;
    ctx.fillRect(-len / 2, -band / 2, len, band);
    if (kind === 'checker') checker(ctx, -len / 2, -band / 2 + 2.5, len, band - 5, (band - 5) / 4);
    else {
      ctx.fillStyle = WHITE;
      for (let k = 0; k < 4; k++) ctx.fillRect(-len / 2, -band / 2 + 3 + k * ((band - 6) / 4) + 1, len, (band - 6) / 8 + 1);
    }
    ctx.fillStyle = WHITE;
    ctx.fillRect(-len / 2, -band / 2, len, 1.5);
    ctx.fillRect(-len / 2, band / 2 - 1.5, len, 1.5);
    ctx.restore();
  }

  /** Çizgili şerit (çizgili uzun kollu): eğik bir bant, içinde yatay beyaz çizgiler. cx, cy = merkez. */
  function stripeBand(ctx, cx, cy, w, h, angle = -0.1) {
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle);
    ctx.beginPath();
    ctx.rect(-w / 2, -h / 2, w, h);
    ctx.clip();
    ctx.fillStyle = WHITE;
    const lw = 3.2;
    for (let y = -h / 2; y < h / 2; y += lw * 2.15) ctx.fillRect(-w / 2, y, w, lw);
    ctx.restore();
  }

  /* ----------------------------------- süsler ----------------------------------- */

  function heartPath(ctx, cx, cy, s) {
    ctx.beginPath();
    ctx.moveTo(cx, cy + s * 0.95);
    ctx.bezierCurveTo(cx - s * 1.7, cy - s * 0.1, cx - s * 0.75, cy - s * 1.45, cx, cy - s * 0.5);
    ctx.bezierCurveTo(cx + s * 0.75, cy - s * 1.45, cx + s * 1.7, cy - s * 0.1, cx, cy + s * 0.95);
    ctx.closePath();
  }

  /** Kalp. fill: dolu / içi boş; halo: etrafında siyah çıkartma boşluğu. */
  function heart(ctx, cx, cy, s, { fill = true, color = WHITE, lw = 1.6, halo = 0 } = {}) {
    if (halo) {
      heartPath(ctx, cx, cy, s + halo);
      ctx.fillStyle = INK;
      ctx.fill();
    }
    heartPath(ctx, cx, cy, s);
    if (fill) {
      ctx.fillStyle = color;
      ctx.fill();
    } else {
      ctx.strokeStyle = color;
      ctx.lineWidth = lw;
      ctx.lineJoin = 'round';
      ctx.stroke();
    }
  }

  /** Dört uçlu parıltı. */
  function sparkle(ctx, cx, cy, r, { color = WHITE, pinch = 0.16 } = {}) {
    const p = r * pinch;
    ctx.beginPath();
    ctx.moveTo(cx, cy - r);
    ctx.quadraticCurveTo(cx + p, cy - p, cx + r, cy);
    ctx.quadraticCurveTo(cx + p, cy + p, cx, cy + r);
    ctx.quadraticCurveTo(cx - p, cy + p, cx - r, cy);
    ctx.quadraticCurveTo(cx - p, cy - p, cx, cy - r);
    ctx.closePath();
    ctx.fillStyle = color;
    ctx.fill();
  }

  /** Beş köşeli yıldız (yuvarlak köşeli). */
  function star(ctx, cx, cy, R, { fill = true, color = WHITE, lw = 1.6, rotate = -Math.PI / 2 } = {}) {
    ctx.beginPath();
    for (let i = 0; i < 10; i++) {
      const a = rotate + (i * Math.PI) / 5;
      const r = i % 2 === 0 ? R : R * 0.46;
      const x = cx + Math.cos(a) * r;
      const y = cy + Math.sin(a) * r;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
    ctx.lineJoin = 'round';
    if (fill) {
      ctx.fillStyle = color;
      ctx.strokeStyle = color;
      ctx.lineWidth = 1.5;
      ctx.fill();
      ctx.stroke();
    } else {
      ctx.strokeStyle = color;
      ctx.lineWidth = lw;
      ctx.stroke();
    }
  }

  /** Tırtıklı (kabarcıklı) yuvarlak çıkartma yolu. */
  function sealPath(ctx, cx, cy, r, bumps = 14) {
    ctx.beginPath();
    const steps = bumps * 10;
    for (let i = 0; i <= steps; i++) {
      const a = (i / steps) * Math.PI * 2;
      const rr = r * (1 + 0.055 * Math.cos(a * bumps));
      const x = cx + Math.cos(a) * rr;
      const y = cy + Math.sin(a) * rr;
      if (i === 0) ctx.moveTo(x, y);
      else ctx.lineTo(x, y);
    }
    ctx.closePath();
  }

  /** Bant (tape) parçası: yarı saydam, hafif eğik, uçları tırtıklı. */
  function tape(ctx, cx, cy, w, h, angle) {
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle);
    ctx.beginPath();
    const teeth = 5;
    ctx.moveTo(-w / 2, -h / 2);
    ctx.lineTo(w / 2, -h / 2);
    for (let i = 1; i <= teeth; i++) ctx.lineTo(w / 2 + (i % 2 ? 2 : 0), -h / 2 + (i * h) / teeth);
    ctx.lineTo(-w / 2, h / 2);
    for (let i = 1; i <= teeth; i++) ctx.lineTo(-w / 2 - (i % 2 ? 2 : 0), h / 2 - (i * h) / teeth);
    ctx.closePath();
    ctx.fillStyle = 'rgba(255,255,255,0.28)';
    ctx.fill();
    ctx.restore();
  }

  /** Zincir halkaları: iki nokta arasında sarkan cüzdan zinciri. sag: sarkma miktarı. */
  function chain(ctx, x0, y0, x1, y1, { sag = 8, link = 11, lw = 1.7, color = WHITE, ends = true } = {}) {
    const cx = (x0 + x1) / 2;
    const cy = (y0 + y1) / 2 + sag * 2;
    const pts = [];
    const N = 160;
    for (let i = 0; i <= N; i++) {
      const t = i / N;
      pts.push([(1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1, (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1]);
    }
    const acc = [0];
    for (let i = 1; i <= N; i++) acc.push(acc[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    const total = acc[N];
    const step = link * 0.78;
    const count = Math.floor(total / step);
    ctx.strokeStyle = color;
    ctx.lineCap = 'round';
    for (let k = 0; k <= count; k++) {
      const d = (k * total) / count;
      let i = 1;
      while (i < N && acc[i] < d) i++;
      const [ax, ay] = pts[i - 1];
      const [bx, by] = pts[i];
      const f = (d - acc[i - 1]) / Math.max(0.0001, acc[i] - acc[i - 1]);
      const px = ax + (bx - ax) * f;
      const py = ay + (by - ay) * f;
      const ang = Math.atan2(by - ay, bx - ax);
      ctx.save();
      ctx.translate(px, py);
      ctx.rotate(ang);
      ctx.lineWidth = lw;
      if (k % 2 === 0) {
        ctx.beginPath();
        ctx.ellipse(0, 0, link * 0.62, link * 0.36, 0, 0, Math.PI * 2);
        ctx.stroke();
      } else {
        ctx.lineWidth = lw * 1.9;
        ctx.beginPath();
        ctx.moveTo(-link * 0.42, 0);
        ctx.lineTo(link * 0.42, 0);
        ctx.stroke();
      }
      ctx.restore();
    }
    if (ends) {
      for (const [x, y] of [[x0, y0], [x1, y1]]) {
        ctx.beginPath();
        ctx.arc(x, y, 3.4, 0, Math.PI * 2);
        ctx.fillStyle = INK;
        ctx.fill();
        ctx.lineWidth = 1.5;
        ctx.stroke();
      }
    }
  }

  /** Çıkartma etiketi (sticker): x,y = sol kenar / dikey orta. Dolu beyaz ya da içi boş çerçeve. { w, h } döner. */
  function tag(ctx, value, x, y, { angle = 0, filled = true, align = 'left', halo = false, size = 8, max, spacing = 1 } = {}) {
    let label = up(value);
    if (max) label = fit(ctx, label, { font: 'px', size, max: max - 18, min: size, spacing }).text;
    const w = Math.ceil(width(ctx, label, 'px', size, spacing)) + 18;
    const h = size + 12;
    const left = align === 'right' ? x - w : align === 'center' ? x - w / 2 : x;
    ctx.save();
    ctx.translate(left + w / 2, y);
    ctx.rotate(angle);
    if (halo) {
      ctx.beginPath();
      ctx.roundRect(-w / 2 - 3, -h / 2 - 3, w + 6, h + 6, 5);
      ctx.fillStyle = INK;
      ctx.fill();
    }
    ctx.beginPath();
    ctx.roundRect(-w / 2, -h / 2, w, h, 3);
    if (filled) {
      ctx.fillStyle = WHITE;
      ctx.fill();
    } else {
      ctx.fillStyle = INK;
      ctx.fill();
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 1.5;
      ctx.stroke();
    }
    txt(ctx, label, 0, size * 0.36, { font: 'px', size, color: filled ? INK : WHITE, align: 'center', spacing });
    ctx.restore();
    return { w, h };
  }

  /** Yan yana etiketler: ilki dolu, sonrakiler çerçeveli; hafif farklı eğimler. Toplam genişliği döner. */
  function tags(ctx, list, x, y, { gap = 10 } = {}) {
    let cx = x;
    list.forEach((value, i) => {
      const { w } = tag(ctx, value, cx, y, { filled: i === 0, angle: i % 2 ? 0.03 : -0.03 });
      cx += w + gap;
    });
    return cx - x - gap;
  }

  /** Verilen şekli (yuvarlak ya da yuvarlatılmış kare) yol olarak ekler. */
  function shapePath(ctx, shape, cx, cy, r) {
    ctx.beginPath();
    if (shape === 'round') ctx.arc(cx, cy, r, 0, Math.PI * 2);
    else ctx.roundRect(cx - r, cy - r, r * 2, r * 2, r * 0.22);
  }

  const lumOf = (d, i) => (d[i] * 0.3 + d[i + 1] * 0.59 + d[i + 2] * 0.11) / 255;

  /** Küçük portreler için: yüksek kontrastlı siyah-beyaz, taneli (fotokopi). */
  function xerox(img, px) {
    const tmp = canvasLib.createCanvas(px, px);
    const t = tmp.getContext('2d');
    t.drawImage(img, 0, 0, px, px);
    const data = t.getImageData(0, 0, px, px);
    const d = data.data;
    const rand = rng(px * 31 + 7);
    for (let i = 0; i < d.length; i += 4) {
      const g = clamp01((lumOf(d, i) - 0.5) * 1.45 + 0.5 + (rand() - 0.5) * 0.1);
      d[i] = d[i + 1] = d[i + 2] = Math.round(g * 255);
      d[i + 3] = 255;
    }
    t.putImageData(data, 0, 0);
    return tmp;
  }

  /** Büyük portreler için: yarım ton (halftone) baskı. Siyah zemin üzerinde parlaklıkla büyüyen beyaz noktalar. */
  function halftone(img, size) {
    const px = Math.round(size * 2);
    const cells = Math.max(24, Math.round(size / 3.1));
    const small = canvasLib.createCanvas(cells, cells);
    const s = small.getContext('2d');
    s.drawImage(img, 0, 0, cells, cells);
    const d = s.getImageData(0, 0, cells, cells).data;
    const out = canvasLib.createCanvas(px, px);
    const o = out.getContext('2d');
    o.fillStyle = BG;
    o.fillRect(0, 0, px, px);
    // ince gri alt katman: noktaların arası tamamen ölü siyah kalmasın
    o.globalAlpha = 0.22;
    o.drawImage(xerox(img, px), 0, 0);
    o.globalAlpha = 1;
    const cell = px / cells;
    o.fillStyle = WHITE;
    for (let j = 0; j < cells; j++) {
      for (let i = 0; i < cells; i++) {
        const g = clamp01((lumOf(d, (j * cells + i) * 4) - 0.5) * 1.35 + 0.52);
        const r = cell * 0.5 * Math.sqrt(g) * 1.2;
        if (r < 0.35) continue;
        o.beginPath();
        o.arc((i + 0.5 + (j % 2 ? 0.25 : -0.25)) * cell, (j + 0.5) * cell, r, 0, Math.PI * 2);
        o.fill();
      }
    }
    return out;
  }

  /**
   * Portre çıkartması: kalın beyaz kenarlı, hafif eğik, ofset baskı gölgeli. Büyükse yarım ton, küçükse fotokopi.
   * Görsel yoksa çizgili zemin ve Anton baş harf. cx, cy = merkez; size = çıkartmanın iç boyutu.
   */
  function photo(ctx, img, name, cx, cy, size, { angle = -0.06, border = 4, shape = 'sq', shadow = true } = {}) {
    const r = size / 2;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle);
    if (shadow) {
      shapePath(ctx, shape, 5, 5, r + border);
      ctx.strokeStyle = DIM;
      ctx.lineWidth = 1.4;
      ctx.stroke();
    }
    shapePath(ctx, shape, 0, 0, r + border);
    ctx.fillStyle = WHITE;
    ctx.fill();
    shapePath(ctx, shape, 0, 0, r);
    ctx.fillStyle = INK;
    ctx.fill();
    ctx.save();
    shapePath(ctx, shape, 0, 0, r);
    ctx.clip();
    if (img) {
      ctx.drawImage(size >= 80 ? halftone(img, size) : xerox(img, Math.max(48, Math.round(size * 2))), -r, -r, size, size);
    } else {
      ctx.strokeStyle = FAINT;
      ctx.lineWidth = Math.max(2, size * 0.05);
      for (let k = -size; k < size * 2; k += size * 0.17) {
        ctx.beginPath();
        ctx.moveTo(-r + k, r);
        ctx.lineTo(-r + k + size, -r);
        ctx.stroke();
      }
      txt(ctx, up(name?.[0] ?? '?'), 0, size * 0.22, { font: 'anton', size: size * 0.6, align: 'center', color: TEXT });
    }
    ctx.restore();
    ctx.restore();
  }

  /** İlerleme çubuğu: çizgili (şeker çubuğu) dolgu, ucunda kalp. */
  function meter(ctx, x, y, w, h, ratio) {
    const r = clamp01(ratio);
    ctx.beginPath();
    ctx.roundRect(x, y, w, h, h / 2);
    ctx.strokeStyle = WHITE;
    ctx.lineWidth = 1.5;
    ctx.stroke();
    const inner = 3.5;
    const fw = (w - inner * 2) * r;
    if (fw > 0.5) {
      ctx.save();
      ctx.beginPath();
      ctx.roundRect(x + inner, y + inner, Math.max(fw, 1), h - inner * 2, (h - inner * 2) / 2);
      ctx.clip();
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 3;
      for (let k = -h; k < fw + h; k += 7) {
        ctx.beginPath();
        ctx.moveTo(x + inner + k, y + h);
        ctx.lineTo(x + inner + k + h, y);
        ctx.stroke();
      }
      ctx.restore();
    }
    const hx = Math.max(x + h * 0.55, Math.min(x + w - h * 0.45, x + inner + fw));
    heart(ctx, hx, y + h / 2 - 0.5, h * 0.5, { halo: 2.2 });
  }

  /** Kalp sırası: n tane, doluları beyaz, kalanı içi boş. */
  function hearts(ctx, x, y, total, filled, s = 6, gap = 17) {
    for (let i = 0; i < total; i++) heart(ctx, x + i * gap, y, s, i < filled ? { fill: true } : { fill: false, color: DIM, lw: 1.3 });
  }

  /** Tırtıklı çıkartma içinde "LV" + sayı. */
  function levelSeal(ctx, cx, cy, r, level, angle = 0.1) {
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(angle);
    sealPath(ctx, 0, 0, r + 4, 14);
    ctx.fillStyle = INK;
    ctx.fill();
    sealPath(ctx, 5, 5, r, 14);
    ctx.strokeStyle = DIM;
    ctx.lineWidth = 1.4;
    ctx.stroke();
    sealPath(ctx, 0, 0, r, 14);
    ctx.fillStyle = WHITE;
    ctx.fill();
    ctx.beginPath();
    ctx.arc(0, 0, r * 0.8, 0, Math.PI * 2);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 1.4;
    ctx.setLineDash([2.5, 3]);
    ctx.stroke();
    ctx.setLineDash([]);
    txt(ctx, 'LV', 0, -r * 0.4, { font: 'px', size: Math.max(7, r * 0.17), color: INK, align: 'center' });
    const s = String(level);
    const k = s.length > 3 ? 0.46 : s.length > 2 ? 0.58 : 0.74;
    txt(ctx, s, 0, r * 0.56, { font: 'anton', size: r * k, color: INK, align: 'center' });
    ctx.restore();
  }

  /** Etiket (küçük, gri pixel) + Anton değer. */
  function stat(ctx, label, value, x, y, { size = 24, max = 120 } = {}) {
    txt(ctx, label, x, y, { font: 'px', size: 8, color: MUTED, upper: true, spacing: 1 });
    const v = fit(ctx, value, { font: 'anton', size, max, min: 12, upper: true, spacing: 0.5 });
    txt(ctx, v.text, x, y + size + 8, { font: 'anton', size: v.size, spacing: 0.5, upper: true });
  }

  const probe = () => canvasLib.createCanvas(1, 1).getContext('2d');

  /* ------------------------------------ kartlar ------------------------------------ */

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const W = 720;
    const H = 282;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 5, { dots: 'br' });
    watermark(ctx, 'level', 226, H - 18, 200);
    cornerTape(ctx, W, H, { corner: 'tr' });

    stripeBand(ctx, 118, 214, 260, 42, -0.12);
    const img = await loadAvatar(avatarUrl);
    photo(ctx, img, name, 118, 140, 140, { angle: -0.055 });
    tape(ctx, 104, 66, 58, 16, 0.14);
    heart(ctx, 190, 212, 17, { halo: 3.5 });
    sparkle(ctx, 40, 98, 13);
    sparkle(ctx, 202, 74, 7);

    const x0 = 248;
    const nameMax = 330;
    tags(ctx, ['Level card', `Rank #${position}`], x0, 48);
    const n = fit(ctx, name, { font: 'anton', size: 56, max: nameMax, min: 22, upper: true, spacing: 0.5 });
    riso(ctx, n.text, x0, 122, { size: n.size });
    const hw = txt(ctx, fmt(xp), x0, 152, { font: 'semi', size: 14 });
    txt(ctx, ` / ${fmt(need)} XP`, x0 + hw, 152, { font: 'semi', size: 14, color: MUTED });
    meter(ctx, x0, 164, nameMax, 20, xp / need);
    levelSeal(ctx, W - 86, 132, 48, level, 0.1);

    const right = W - 36;
    chain(ctx, x0, 210, right, 210, { sag: 5 });
    [
      ['Total XP', fmt(totalXp)],
      ['Messages', fmt(messages)],
      ['Voice', `${fmt(voiceMin)} min`],
    ].forEach(([k, v], i) => stat(ctx, k, v, x0 + i * ((right - x0) / 3), 234, { max: 130 }));
    return canvas.toBuffer('image/png');
  }

  async function welcome({ name, avatarUrl, server, count }) {
    const W = 760;
    const H = 320;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 9, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    stripeBand(ctx, 152, 246, 300, 48, -0.12);
    const img = await loadAvatar(avatarUrl);
    photo(ctx, img, name, 152, 160, 190, { angle: -0.05, border: 5 });
    tape(ctx, 130, 58, 68, 18, 0.1);
    heart(ctx, 248, 248, 22, { halo: 4 });
    sparkle(ctx, 44, 86, 14);
    sparkle(ctx, 256, 82, 8);

    const x0 = 310;
    const right = W - 70;
    tag(ctx, `Uye #${fmt(count)}`, x0, 52, { angle: -0.03 });
    const t = hero(ctx, 'Hoş geldin', x0, 138, { size: 92, max: right - x0 - 30, min: 40 });
    sparkle(ctx, x0 + t.w + 18, 90, 11);
    sparkle(ctx, x0 + t.w + 36, 112, 6);
    const n = fit(ctx, name, { font: 'anton', size: 46, max: W - 40 - x0, min: 20, upper: true, spacing: 0.5 });
    riso(ctx, n.text, x0, 200, { size: n.size });
    chain(ctx, x0, 226, W - 40, 226, { sag: 6 });
    const s = fit(ctx, server, { font: 'semi', size: 14, max: W - 40 - x0, min: 10, upper: true, spacing: 2.4 });
    txt(ctx, s.text, x0, 266, { font: 'semi', size: s.size, color: MUTED, spacing: 2.4 });
    return canvas.toBuffer('image/png');
  }

  const ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI'];

  async function profile({ name, avatarUrl, games }) {
    const W = 720;
    const BLOCK = 100;
    const shown = games.slice(0, 3);
    const top = 160;
    const H = shown.length ? top + shown.length * (BLOCK + 20) + 14 : 186;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 11, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    const img = await loadAvatar(avatarUrl);
    photo(ctx, img, name, 88, 86, 92, { angle: -0.07, border: 4 });
    tape(ctx, 74, 38, 44, 13, 0.3);
    heart(ctx, 136, 126, 12, { halo: 2.8 });
    tag(ctx, '5v5 profile', 166, 52, { angle: -0.02 });
    const n = fit(ctx, name, { font: 'anton', size: 46, max: W - 166 - 120, min: 20, upper: true, spacing: 0.5 });
    riso(ctx, n.text, 166, 108, { size: n.size });
    txt(ctx, shown.length ? 'Match record' : 'No matches played yet.', 166, 134, { font: 'semi', size: 14, color: MUTED });

    shown.forEach((gm, i) => {
      const x = 30;
      const w = W - 60;
      const y = top + i * (BLOCK + 20);
      ctx.beginPath();
      ctx.roundRect(x + 4, y + 4, w, BLOCK, 8);
      ctx.strokeStyle = DIM;
      ctx.lineWidth = 1.3;
      ctx.stroke();
      ctx.beginPath();
      ctx.roundRect(x, y, w, BLOCK, 8);
      ctx.fillStyle = INK;
      ctx.fill();
      ctx.strokeStyle = WHITE;
      ctx.lineWidth = 1.5;
      ctx.stroke();
      tag(ctx, gm.name, x + 18, y, { angle: i % 2 ? 0.025 : -0.025, halo: true, max: 190 });
      const rn = ROMAN[gm.tier.level - 1] ?? '';
      txt(ctx, gm.tier.label ?? `${gm.tier.name} ${rn}`, x + w - 20, y + 30, { font: 'px', size: 9, align: 'right', upper: true, spacing: 1 });

      txt(ctx, 'ELO', x + 22, y + 38, { font: 'px', size: 8, color: MUTED, spacing: 1 });
      riso(ctx, fmt(gm.elo), x + 22, y + 84, { size: 40 });

      const total = gm.wins + gm.losses;
      const rate = total ? gm.wins / total : 0;
      const mx = x + 200;
      txt(ctx, `${gm.wins}W`, mx, y + 56, { font: 'anton', size: 22 });
      txt(ctx, `${gm.losses}L`, mx + 52, y + 56, { font: 'anton', size: 22, color: MUTED });
      txt(ctx, `${Math.round(rate * 100)}%`, mx + 190, y + 56, { font: 'semi', size: 14, color: MUTED, align: 'right' });
      meter(ctx, mx, y + 66, 190, 14, rate);

      const form = gm.form.slice(-5).map((r) => (r === 'G' ? 'W' : r === 'M' ? 'L' : r));
      if (form.length) {
        txt(ctx, 'Form', x + w - 20, y + 62, { font: 'px', size: 8, color: MUTED, align: 'right', upper: true, spacing: 1 });
        form.forEach((r, di) => {
          const hx = x + w - 20 - (form.length - 1 - di) * 22 - 6;
          heart(ctx, hx, y + 80, 7, r === 'W' ? { fill: true } : { fill: false, color: MUTED, lw: 1.4 });
        });
      }
    });
    return canvas.toBuffer('image/png');
  }

  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    const W = 660;
    const ROW = 62;
    const top = 136;
    const H = top + rows.length * ROW + 30;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 13, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    tags(ctx, pages > 1 ? [category, `Page ${page}/${pages}`] : [category], 34, 48);
    hero(ctx, title, 34, 106, { size: 58, max: W - 150, min: 28 });

    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    rows.forEach((row, i) => {
      const y = top + i * ROW;
      const first = row.rank === 1;
      if (first) {
        // birinci: hafif eğik, çerçeveli çıkartma şerit
        ctx.save();
        ctx.translate(W / 2, y + ROW / 2);
        ctx.rotate(-0.008);
        ctx.beginPath();
        ctx.roundRect(-W / 2 + 26, -ROW / 2 + 7, W - 52, ROW - 10, 8);
        ctx.strokeStyle = DIM;
        ctx.lineWidth = 1.3;
        ctx.stroke();
        ctx.beginPath();
        ctx.roundRect(-W / 2 + 22, -ROW / 2 + 3, W - 52, ROW - 10, 8);
        ctx.fillStyle = INK;
        ctx.fill();
        ctx.strokeStyle = WHITE;
        ctx.lineWidth = 1.6;
        ctx.stroke();
        ctx.restore();
      } else if (i > 0 && rows[i - 1].rank !== 1) {
        ctx.strokeStyle = DIM;
        ctx.lineWidth = 1;
        ctx.setLineDash([3, 4]);
        ctx.beginPath();
        ctx.moveTo(30, y);
        ctx.lineTo(W - 30, y);
        ctx.stroke();
        ctx.setLineDash([]);
      }
      const cy = y + ROW / 2 - (first ? 2 : 0);
      txt(ctx, String(row.rank).padStart(2, '0'), 44, cy + 10, { font: 'anton', size: 26, color: first ? WHITE : MUTED });
      photo(ctx, avatars[i], row.name, 112, cy, 38, { angle: 0, shape: 'round', border: 2, shadow: false });
      const n = fit(ctx, row.name, { font: 'anton', size: 22, max: 270, min: 13, upper: true, spacing: 0.4 });
      const nw = txt(ctx, n.text, 148, cy + (row.sub ? 2 : 8), { font: 'anton', size: n.size, spacing: 0.4, upper: true });
      if (first) heart(ctx, 148 + nw + 14, cy - 6, 6.5);
      if (row.sub) {
        const s = fit(ctx, row.sub, { font: 'semi', size: 12, max: 290, min: 9 });
        txt(ctx, s.text, 148, cy + 19, { font: 'semi', size: s.size, color: MUTED });
      }
      txt(ctx, row.main, W - 44, cy + (row.unit ? 5 : 10), { font: 'anton', size: 28, align: 'right' });
      if (row.unit) txt(ctx, row.unit, W - 44, cy + 19, { font: 'px', size: 8, color: MUTED, align: 'right', spacing: 1 });
    });
    return canvas.toBuffer('image/png');
  }

  /** Takım başlık şeridi: A çizgili, B dama. */
  function teamBar(ctx, x, y, w, key) {
    const h = 26;
    ctx.save();
    ctx.beginPath();
    ctx.rect(x, y, w, h);
    ctx.clip();
    if (key === 'A') {
      ctx.fillStyle = WHITE;
      for (let k = 2; k < h - 2; k += 6) ctx.fillRect(x, y + k, w, 3);
    } else {
      checker(ctx, x, y + 1, w, h - 2, 6);
    }
    ctx.restore();
    ctx.fillStyle = WHITE;
    ctx.fillRect(x, y, w, 1.5);
    ctx.fillRect(x, y + h - 1.5, w, 1.5);
    return h;
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const W = 800;
    const colW = 350;
    const gap = W - 2 * 32 - 2 * colW;
    const subLines = subtitle ? wrap(probe(), subtitle, 'semi', 14, W - 64 - 120).slice(0, 2) : [];
    const ROW = 46;
    const rows = Math.max(teams.A.length, teams.B.length);
    const head = 128 + subLines.length * 20;
    const H = head + 26 + 10 + rows * ROW + 50;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 17, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    tag(ctx, category, 32, 46, { angle: -0.03, max: W - 200 });
    hero(ctx, title, 32, 104, { size: 70, max: W - 64 - 130, min: 30 });
    subLines.forEach((l, i) => txt(ctx, l, 32, 132 + i * 20, { font: 'semi', size: 14, color: MUTED }));

    for (const [i, key] of ['A', 'B'].entries()) {
      const x = 32 + i * (colW + gap);
      const y = head;
      const won = phase === 'result' && winner === key;
      const barH = teamBar(ctx, x, y, colW, key);
      tag(ctx, `Team ${key}`, x + 10, y + barH / 2, { halo: true, angle: i ? 0.02 : -0.02 });
      if (won) {
        const wt = tag(ctx, 'Winner', x + colW - 10, y + barH / 2, { halo: true, align: 'right', angle: 0.03 });
        const sx = x + colW - 10 - wt.w - 14;
        star(ctx, sx, y + barH / 2, 11, { color: INK });
        star(ctx, sx, y + barH / 2, 8.5);
      }
      const list = teams[key];
      const avatars = await Promise.all(list.map((p) => loadAvatar(p.avatarUrl)));
      list.forEach((p, r) => {
        const ry = y + barH + 8 + r * ROW;
        const cy = ry + ROW / 2;
        photo(ctx, avatars[r], p.name, x + 18, cy, 28, { angle: 0, shape: 'round', border: 2, shadow: false });
        const n = fit(ctx, p.name, { font: 'anton', size: 19, max: 170, min: 11, upper: true, spacing: 0.4 });
        const hasRole = phase === 'start' && p.role;
        txt(ctx, n.text, x + 44, cy + (hasRole ? 0 : 7), { font: 'anton', size: n.size, spacing: 0.4, upper: true });
        if (hasRole) txt(ctx, p.role, x + 44, cy + 15, { font: 'px', size: 7, color: MUTED, upper: true, spacing: 1 });
        if (phase === 'start') {
          txt(ctx, fmt(p.elo), x + colW - 6, cy + 8, { font: 'anton', size: 20, align: 'right' });
        } else {
          txt(ctx, fmt(p.elo), x + colW - 70, cy + 6, { font: 'semi', size: 14, color: MUTED, align: 'right' });
          const d = `${p.delta >= 0 ? '+' : '-'}${Math.abs(p.delta)}`;
          txt(ctx, d, x + colW - 6, cy + 8, { font: 'anton', size: 21, align: 'right', color: p.delta >= 0 ? WHITE : MUTED });
        }
        if (r < list.length - 1) {
          ctx.fillStyle = FAINT;
          ctx.fillRect(x, ry + ROW, colW, 1);
        }
      });
    }
    // ortada VS çıkartması
    ctx.save();
    ctx.translate(W / 2, head + 13);
    ctx.rotate(-0.12);
    sealPath(ctx, 0, 0, 19, 10);
    ctx.fillStyle = INK;
    ctx.fill();
    sealPath(ctx, 0, 0, 16, 10);
    ctx.fillStyle = WHITE;
    ctx.fill();
    txt(ctx, 'VS', 0, 6, { font: 'anton', size: 16, color: INK, align: 'center' });
    ctx.restore();

    chain(ctx, 32, H - 26, W - 32, H - 26, { sag: 4 });
    return canvas.toBuffer('image/png');
  }

  async function levelUp({ name, avatarUrl, level, reward }) {
    const W = 660;
    const H = 210;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 19, { dots: 'bl' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    stripeBand(ctx, 90, 150, 176, 34, -0.12);
    const img = await loadAvatar(avatarUrl);
    photo(ctx, img, name, 98, 104, 100, { angle: -0.06, shape: 'round', border: 4 });
    tape(ctx, 82, 48, 50, 14, 0.25);
    heart(ctx, 150, 150, 13, { halo: 3 });

    const x0 = 188;
    const textMax = W - x0 - 160;
    const t = hero(ctx, 'Level up!', x0, 84, { size: 62, max: textMax, min: 30 });
    sparkle(ctx, x0 + t.w + 14, 48, 9);
    const n = fit(ctx, name, { font: 'anton', size: 30, max: textMax, min: 14, upper: true, spacing: 0.5 });
    riso(ctx, n.text, x0, 142, { size: n.size });
    const r = fit(ctx, reward ? `Role: ${reward}` : 'Keep going!', { font: 'semi', size: 14, max: textMax, min: 10 });
    txt(ctx, r.text, x0, 168, { font: 'semi', size: r.size, color: MUTED });
    levelSeal(ctx, W - 92, 112, 54, level, 0.1);
    return canvas.toBuffer('image/png');
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const W = 640;
    const H = 246;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 23, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    stripeBand(ctx, 90, 172, 176, 36, -0.12);
    const img = await loadAvatar(avatarUrl);
    photo(ctx, img, name, 100, 120, 106, { angle: -0.06, shape: 'round', border: 4 });
    tape(ctx, 84, 60, 50, 14, 0.25);
    heart(ctx, 154, 170, 13, { halo: 3 });

    const x0 = 196;
    const right = W - 70;
    tags(ctx, ['Wallet', `Rank #${position}`], x0, 48);
    const n = fit(ctx, name, { font: 'anton', size: 34, max: right - x0, min: 14, upper: true, spacing: 0.5 });
    riso(ctx, n.text, x0, 102, { size: n.size });

    // para: yıldız sikkesi + miktar
    ctx.beginPath();
    ctx.arc(x0 + 20, 150, 20, 0, Math.PI * 2);
    ctx.fillStyle = WHITE;
    ctx.fill();
    star(ctx, x0 + 20, 150.5, 11, { color: INK });
    const cur = up(currency);
    const curW = width(ctx, cur, 'px', 9, 1);
    const bal = fit(ctx, fmt(balance), { font: 'anton', size: 64, max: W - 40 - x0 - 54 - curW - 14, min: 24, spacing: 0.5 });
    const bw = riso(ctx, bal.text, x0 + 52, 176, { size: bal.size });
    txt(ctx, cur, x0 + 52 + bw + 12, 176, { font: 'px', size: 9, color: MUTED, spacing: 1 });
    if (streak > 0) {
      const shown = Math.min(7, streak);
      hearts(ctx, x0 + 6, 210, shown, shown, 5.5, 15);
      txt(ctx, `${streak}d streak`, x0 + 6 + shown * 15 + 4, 213, { font: 'px', size: 8, color: MUTED, upper: true, spacing: 1 });
    }
    return canvas.toBuffer('image/png');
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const W = 700;
    const H = 304;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 29, { dots: 'br' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    // büyük kalp çıkartması (içinde baş harf), arkasında çizgili şerit
    stripeBand(ctx, 114, 206, 240, 44, -0.12);
    ctx.save();
    ctx.translate(114, 150);
    ctx.rotate(-0.12);
    heartPath(ctx, 0, 0, 72);
    ctx.fillStyle = INK;
    ctx.fill();
    heart(ctx, 5, 5, 66, { fill: false, color: DIM, lw: 1.4 });
    heart(ctx, 0, 0, 66);
    txt(ctx, up(name?.[0] ?? '?'), 0, 30, { font: 'anton', size: 84, color: INK, align: 'center' });
    ctx.restore();
    sparkle(ctx, 40, 70, 12);
    sparkle(ctx, 192, 72, 8);
    sparkle(ctx, 190, 236, 10);
    tape(ctx, 114, 58, 54, 15, 0.15);

    const x0 = 244;
    const right = W - 40;
    tag(ctx, style, x0, 48, { angle: -0.03, max: right - x0 - 70 });
    const n = fit(ctx, name, { font: 'anton', size: 54, max: right - x0, min: 18, upper: true, spacing: 0.5 });
    riso(ctx, n.text, x0, 114, { size: n.size });

    txt(ctx, 'Yakinlik', x0, 146, { font: 'px', size: 8, color: MUTED, upper: true, spacing: 1 });
    txt(ctx, stage, x0 + 82, 148, { font: 'anton', size: 18, upper: true, spacing: 0.8 });
    const ratio = to === null ? 1 : (closeness - from) / (to - from);
    meter(ctx, x0, 158, right - x0, 20, ratio);
    txt(ctx, to === null ? `${fmt(closeness)} puan · en yuksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, x0, 200, { font: 'semi', size: 14, color: MUTED });

    chain(ctx, x0, 222, right, 222, { sag: 4 });
    [
      ['Birlikte', `${days} gun`],
      ['Seri', `${streak} gun`],
      ['Mesaj', fmt(messages)],
      ['Not', hasNotes ? 'var' : 'yok'],
    ].forEach(([k, v], i) => stat(ctx, k, v, x0 + i * ((right - x0) / 4), 248, { size: 20, max: 100 }));
    return canvas.toBuffer('image/png');
  }

  const bannerCache = new Map();

  /** Panel başlığı: eğik etiket, dev başlık, sağda bant üstüne yapışmış çıkartma kümesi. */
  function banner({ category, title, subtitle, split, locale }) {
    const key = JSON.stringify([category, title, subtitle, split, locale]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const W = 900;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 31, { dots: 'bl' });
    cornerTape(ctx, W, H, { corner: 'tr', band: 30, inset: 58 });

    const maxW = 540;
    tag(ctx, category, 44, 46, { angle: -0.03, max: maxW });
    hero(ctx, title, 44, 146, { size: 96, max: maxW, min: 36 });
    if (subtitle) {
      const s = fit(ctx, subtitle, { font: 'semi', size: 16, max: maxW, min: 11 });
      txt(ctx, s.text, 46, 190, { font: 'semi', size: s.size, color: MUTED });
    }

    // sağ: çizgili şerit + çıkartma kümesi
    stripeBand(ctx, 742, 182, 300, 46, -0.14);
    if (split) {
      ctx.save();
      ctx.translate(706, 122);
      ctx.rotate(-0.1);
      heartPath(ctx, 0, 0, 62);
      ctx.fillStyle = INK;
      ctx.fill();
      heart(ctx, 4, 4, 56, { fill: false, color: DIM, lw: 1.4 });
      heart(ctx, 0, 0, 56);
      ctx.restore();
      ctx.save();
      ctx.translate(792, 140);
      ctx.rotate(0.14);
      star(ctx, 0, 0, 48, { color: INK });
      star(ctx, 0, 0, 40, { color: WHITE });
      ctx.restore();
    } else {
      ctx.save();
      ctx.translate(744, 124);
      ctx.rotate(-0.1);
      heartPath(ctx, 0, 0, 77);
      ctx.fillStyle = INK;
      ctx.fill();
      heart(ctx, 5, 5, 70, { fill: false, color: DIM, lw: 1.4 });
      heart(ctx, 0, 0, 70);
      // çatlak
      ctx.strokeStyle = INK;
      ctx.lineWidth = 4;
      ctx.lineJoin = 'miter';
      ctx.beginPath();
      ctx.moveTo(-6, -50);
      ctx.lineTo(8, -26);
      ctx.lineTo(-10, -6);
      ctx.lineTo(10, 16);
      ctx.lineTo(-2, 40);
      ctx.stroke();
      ctx.restore();
    }
    sparkle(ctx, 640, 62, 14);
    sparkle(ctx, 664, 200, 8);
    sparkle(ctx, 858, 196, 11);
    tape(ctx, split ? 706 : 744, 54, 58, 15, 0.12);

    const png = canvas.toBuffer('image/png');
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: çatlak kalp çıkartması, arkasında çizgili şerit. */
  function logo(size = 512) {
    const canvas = canvasLib.createCanvas(size, size);
    const ctx = canvas.getContext('2d');
    ctx.scale(size / 512, size / 512);
    paper(ctx, 512, 512, 3, { dots: null });

    stripeBand(ctx, 256, 300, 420, 92, -0.14);
    ctx.save();
    ctx.translate(256, 262);
    ctx.rotate(-0.1);
    heartPath(ctx, 0, 0, 166);
    ctx.fillStyle = INK;
    ctx.fill();
    heart(ctx, 12, 12, 150, { fill: false, color: DIM, lw: 3 });
    heart(ctx, 0, 0, 150);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 11;
    ctx.lineJoin = 'miter';
    ctx.beginPath();
    ctx.moveTo(-14, -112);
    ctx.lineTo(20, -56);
    ctx.lineTo(-22, -12);
    ctx.lineTo(24, 36);
    ctx.lineTo(-4, 92);
    ctx.stroke();
    ctx.restore();
    sparkle(ctx, 118, 120, 30);
    sparkle(ctx, 398, 140, 18);
    sparkle(ctx, 404, 404, 22);
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    const W = 680;
    const H = 240;
    const { canvas, ctx } = make(W, H);
    paper(ctx, W, H, 37, { dots: 'bl' });
    cornerTape(ctx, W, H, { corner: 'tr' });

    const maxW = 400;
    hero(ctx, name, 36, 124, { size: 86, max: maxW, min: 34 });
    const parts = String(tagline)
      .split(/\s*[•·|]\s*/)
      .filter(Boolean)
      .slice(0, 4);
    let x = 36;
    let y = 164;
    parts.forEach((part, i) => {
      const w = Math.ceil(width(ctx, up(part), 'px', 8, 1)) + 18;
      if (x + w > 36 + maxW + 20) {
        x = 36;
        y += 28;
      }
      tag(ctx, part, x, y, { angle: i % 2 ? 0.025 : -0.025, filled: i === 0 });
      x += w + 10;
    });

    stripeBand(ctx, 566, 168, 220, 40, -0.14);
    ctx.save();
    ctx.translate(560, 118);
    ctx.rotate(-0.1);
    heartPath(ctx, 0, 0, 58);
    ctx.fillStyle = INK;
    ctx.fill();
    heart(ctx, 4, 4, 52, { fill: false, color: DIM, lw: 1.4 });
    heart(ctx, 0, 0, 52);
    ctx.strokeStyle = INK;
    ctx.lineWidth = 4;
    ctx.beginPath();
    ctx.moveTo(-5, -40);
    ctx.lineTo(7, -20);
    ctx.lineTo(-9, -4);
    ctx.lineTo(8, 12);
    ctx.lineTo(-2, 32);
    ctx.stroke();
    ctx.restore();
    sparkle(ctx, 494, 58, 12);
    sparkle(ctx, 624, 196, 10);
    return canvas.toBuffer('image/png');
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
