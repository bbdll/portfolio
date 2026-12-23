/**
 * ASCII sahne motoru. Her görsel iki adımda üretilir:
 *
 * 1. Sahne: renkli ve hareketli bir görüntü çizilir. Arka planda döngüsel bir gölgelendirici (renkleri üyenin avatarından türetilir),
 *    üstünde yuvarlak portre, büyük yazılar ve küreler.
 * 2. ASCII'ye çevirme: sahnenin tamamı 5 px'lik kare hücrelere bölünür (760 px genişlikte ~11.000 karakter). Her hücrede parlaklık
 *    karakteri (` .:-=+*#%@`), sahnenin rengi karakterin rengini belirler.
 *
 * Okunması gereken küçük bilgiler (üye no, XP, etiketler) ayrı bir terminal ızgarasında (JetBrains Mono 14 px) sahnenin üstüne yazılır;
 * altlarındaki ASCII hücreleri boşaltılır. Sahne t ∈ [0, 1) ile döngüsel hareket eder: PNG tek kare, GIF kesintisiz döngü.
 */
const path = require('node:path');

const RAMP = ' .:-=+*#%@';
const FS = 14; // terminal ızgarası font boyutu
const CW = FS * 0.6; // JetBrains Mono karakter genişliği
const CH = FS * 1.32; // satır yüksekliği (kutu çizim karakterleri satırlar arasında birleşir)
const ASC = FS * 1.02;
const F = 5; // ASCII hücresi (px)
const SS = 3; // sahne süper örnekleme katsayısı
const TAU = Math.PI * 2;

module.exports = (core) => {
  const { canvasLib, ACCENT, BG } = core;
  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'JetBrainsMono-Regular.ttf'), 'JetBrains Mono');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'JetBrainsMono-Bold.ttf'), 'JetBrains Mono Bold');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PressStart2P-Regular.ttf'), 'Press Start 2P');

  const hexRgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const clamp01 = (n) => Math.max(0, Math.min(1, n));
  const lerp = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k);
  // Yazı rengi: vurgu rengi beyaz (varsayılan) ise kâğıt beyazı; vurgu: amber.
  const TEXT = ACCENT.toLowerCase() === '#ffffff' ? [244, 237, 225] : hexRgb(ACCENT);
  const AMBER = [255, 176, 0];
  const rgba = (c, a = 1) => `rgba(${c[0] | 0},${c[1] | 0},${c[2] | 0},${a})`;

  const hash = (str) => [...String(str)].reduce((h, c) => (Math.imul(h, 31) + c.codePointAt(0)) >>> 0, 7);

  function hsl(h, s, l) {
    h = (((h % 360) + 360) % 360) / 360;
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
    const p = 2 * l - q;
    const f = (t) => {
      t = (t + 1) % 1;
      if (t < 1 / 6) return p + (q - p) * 6 * t;
      if (t < 1 / 2) return q;
      if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
      return p;
    };
    return [f(h + 1 / 3), f(h), f(h - 1 / 3)].map((v) => Math.round(v * 255));
  }

  /** Avatarın baskın tonu (doygun piksellerin ortalama hue'su); avatar yoksa ya da gri ise amber. */
  function hueOf(img) {
    if (!img) return { h: 34, s: 0.85 };
    const c = canvasLib.createCanvas(16, 16);
    const x = c.getContext('2d');
    x.drawImage(img, 0, 0, 16, 16);
    const d = x.getImageData(0, 0, 16, 16).data;
    let sx = 0;
    let sy = 0;
    let sat = 0;
    for (let i = 0; i < d.length; i += 4) {
      const max = Math.max(d[i], d[i + 1], d[i + 2]) / 255;
      const min = Math.min(d[i], d[i + 1], d[i + 2]) / 255;
      const s = max ? (max - min) / max : 0;
      if (s < 0.2 || max < 0.15) continue;
      const r = d[i] / 255;
      const g = d[i + 1] / 255;
      const b = d[i + 2] / 255;
      const dd = max - min;
      let h = max === r ? ((g - b) / dd) % 6 : max === g ? (b - r) / dd + 2 : (r - g) / dd + 4;
      h *= 60;
      sx += Math.cos((h * Math.PI) / 180) * s;
      sy += Math.sin((h * Math.PI) / 180) * s;
      sat += s;
    }
    if (sat < 3) return { h: 34, s: 0.85 };
    return { h: (Math.atan2(sy, sx) * 180) / Math.PI, s: Math.max(0.5, Math.min(0.9, sat / 256 + 0.4)) };
  }

  /** Fotoğraf yoksa: baş-omuz silüeti. */
  function silhouette(ctx, x, y, w, h, color) {
    const g = ctx.createRadialGradient(x + w * 0.5, y + h * 0.3, 0, x + w * 0.5, y + h * 0.5, Math.max(w, h) * 0.7);
    g.addColorStop(0, rgba(lerp(color, [0, 0, 0], 0.55)));
    g.addColorStop(1, rgba(lerp(color, [0, 0, 0], 0.9)));
    ctx.fillStyle = g;
    ctx.fillRect(x, y, w, h);
    ctx.fillStyle = rgba(lerp(color, [255, 255, 255], 0.35));
    ctx.beginPath();
    ctx.ellipse(x + w * 0.5, y + h * 1.02, w * 0.4, h * 0.3, 0, 0, TAU);
    ctx.fill();
    ctx.fillStyle = rgba(lerp(color, [255, 255, 255], 0.6));
    ctx.beginPath();
    ctx.ellipse(x + w * 0.5, y + h * 0.44, w * 0.19, h * 0.23, 0, 0, TAU);
    ctx.fill();
  }

  function screen(cols, rows, { seed = 1, img = null } = {}) {
    const W = Math.round(cols * CW);
    const H = Math.round(rows * CH);
    const fc = Math.floor(W / F);
    const fr = Math.floor(H / F);
    const cells = new Array(cols * rows).fill(null); // terminal ızgarası: { ch, tone, bold, accent }
    const reserved = new Uint8Array(cols * rows); // altındaki ASCII hücreleri boşaltılır
    const ops = []; // sahne çizim adımları: (ctx, t, k) => void; k = sahne px / kart px

    const { h, s } = hueOf(img);
    const pal = { a: hsl(h, s, 0.42), b: hsl(h + 38, s, 0.5), c: hsl(h - 42, s * 0.9, 0.36), light: hsl(h + 10, s * 0.5, 0.82) };
    const S = { cols, rows, W, H, palette: pal };

    /* ------------------------------ terminal ızgarası ------------------------------ */

    S.reserve = (x, y, w, hh) => {
      for (let yy = y; yy < y + hh; yy++) for (let xx = x; xx < x + w; xx++) if (xx >= 0 && xx < cols && yy >= 0 && yy < rows) reserved[yy * cols + xx] = 1;
    };

    S.put = (x, y, str, { tone = 1, bold = false, accent = false } = {}) => {
      const chars = [...String(str)];
      chars.forEach((ch, i) => {
        const cx = x + i;
        if (cx < 0 || cx >= cols || y < 0 || y >= rows) return;
        cells[y * cols + cx] = { ch, tone, bold, accent };
      });
      S.reserve(x - 1, y, chars.length + 2, 1);
      return chars.length;
    };

    /** Metin: `max` sütuna sığmazsa "…" ile kesilir; align 'right' ise x sağ kenar, 'center' ise orta. */
    S.text = (x, y, str, { max = cols, align = 'left', ...o } = {}) => {
      let chars = [...String(str)];
      if (chars.length > max) chars = [...chars.slice(0, Math.max(1, max - 1)), '…'];
      const x0 = align === 'right' ? x - chars.length + 1 : align === 'center' ? Math.round(x - chars.length / 2) : x;
      S.put(x0, y, chars.join(''), o);
      return chars.length;
    };

    S.hline = (x, y, w, { ch = '─', ...o } = {}) => S.put(x, y, ch.repeat(Math.max(0, w)), o);

    /** İlerleme barı: █ dolu (amber), ░ boş. */
    S.bar = (x, y, w, ratio) => {
      const full = Math.round(clamp01(ratio) * w);
      S.put(x, y, '█'.repeat(full), { accent: true });
      S.put(x + full, y, '░'.repeat(w - full), { tone: 0.35 });
    };

    /* ----------------------------------- sahne ----------------------------------- */

    const px = (x) => x * CW;
    const py = (y) => y * CH;

    /** Yuvarlak renkli portre; üzerinden döngüyle yumuşak bir ışık geçer. */
    S.portrait = (x, y, w, hh, image) => {
      const cx = px(x + w / 2);
      const cy = py(y + hh / 2);
      const r = Math.min(px(w), py(hh)) / 2;
      ops.push((ctx, t) => {
        ctx.save();
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, TAU);
        ctx.clip();
        if (image) {
          const sq = Math.min(image.width, image.height);
          ctx.drawImage(image, (image.width - sq) / 2, (image.height - sq) / 2, sq, sq, cx - r, cy - r, r * 2, r * 2);
        } else silhouette(ctx, cx - r, cy - r, r * 2, r * 2, pal.a);
        // döngüsel çapraz ışık
        const p = (t * 1.6) % 1.6 - 0.3;
        const lx = cx - r + p * 2 * r;
        const g = ctx.createLinearGradient(lx - r * 0.35, cy - r, lx + r * 0.35, cy + r);
        g.addColorStop(0, 'rgba(255,255,255,0)');
        g.addColorStop(0.5, 'rgba(255,255,255,0.22)');
        g.addColorStop(1, 'rgba(255,255,255,0)');
        ctx.fillStyle = g;
        ctx.fillRect(cx - r, cy - r, r * 2, r * 2);
        ctx.restore();
        // ince ışık halkası
        ctx.beginPath();
        ctx.arc(cx, cy, r + 3, 0, TAU);
        ctx.strokeStyle = rgba(pal.light, 0.5 + 0.25 * Math.sin(t * TAU));
        ctx.lineWidth = 3;
        ctx.stroke();
      });
    };

    /**
     * Büyük yazı (sahnede çizilir, ASCII'ye çevrilince karakterlerden oluşan harfler olur). Bölgeye en az `minPx` font boyutunda
     * sığmazsa false döner; çağıran normal metne düşer.
     */
    S.big = (x, y, w, hh, str, { align = 'left', minPx = 40, maxPx = 120, font = '"Inter ExtraBold"' } = {}) => {
      const m = canvasLib.createCanvas(1, 1).getContext('2d');
      let size = Math.min(maxPx, py(hh) * 0.95);
      m.font = `${size}px ${font}`;
      const tw = m.measureText(str).width;
      if (tw > px(w)) size *= px(w) / tw;
      if (size < minPx) return false;
      m.font = `${size}px ${font}`;
      const width = m.measureText(str).width;
      const x0 = align === 'center' ? px(x) + (px(w) - width) / 2 : align === 'right' ? px(x + w) - width : px(x);
      const base = py(y) + (py(hh) + size * 0.52) / 2;
      ops.push((ctx, t) => {
        ctx.font = `${size}px ${font}`;
        ctx.textBaseline = 'alphabetic';
        ctx.textAlign = 'left';
        // arka plandan ayırmak için koyu hâle
        ctx.save();
        ctx.shadowColor = 'rgba(0,0,0,0.95)';
        ctx.shadowBlur = Math.min(size * 0.35, 22);
        ctx.fillStyle = 'rgba(0,0,0,0.9)';
        ctx.fillText(str, x0, base);
        ctx.restore();
        const g = ctx.createLinearGradient(x0, base - size * 0.75, x0 + width, base);
        const k = 0.5 + 0.5 * Math.sin(t * TAU);
        g.addColorStop(0, rgba(lerp(TEXT, pal.light, 0.3)));
        g.addColorStop(clamp01(0.2 + 0.6 * k), rgba([255, 255, 255]));
        g.addColorStop(1, rgba(lerp(TEXT, pal.b, 0.35)));
        ctx.fillStyle = g;
        ctx.fillText(str, x0, base);
      });
      return true;
    };

    /** Işıklı küre; ışık kaynağı döngüyle döner. */
    S.sphere = (x, y, w, hh, { hueShift = 0 } = {}) => {
      const cx = px(x + w / 2);
      const cy = py(y + hh / 2);
      const r = Math.min(px(w), py(hh)) / 2 - 2;
      const base = hueShift ? pal.b : pal.a;
      ops.push((ctx, t) => {
        const a = t * TAU + hueShift;
        const lx = cx + Math.cos(a) * r * 0.45 - r * 0.15;
        const ly = cy - r * 0.35 + Math.sin(a) * r * 0.15;
        const g = ctx.createRadialGradient(lx, ly, r * 0.05, cx, cy, r);
        g.addColorStop(0, rgba(lerp(base, [255, 255, 255], 0.75)));
        g.addColorStop(0.35, rgba(base));
        g.addColorStop(1, rgba(lerp(base, [0, 0, 0], 0.88)));
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, TAU);
        ctx.fill();
      });
    };

    /** Döngüsel arka plan: avatar tonlarında akan şeritler, kenarlara doğru kararır. */
    function background(t) {
      const c = canvasLib.createCanvas(fc, fr);
      const x = c.getContext('2d');
      const img = x.createImageData(fc, fr);
      const ph = t * TAU;
      const sd = (seed % 13) * 0.7;
      for (let j = 0; j < fr; j++) {
        for (let i = 0; i < fc; i++) {
          const u = i / fc;
          const v = j / fr;
          const w1 = Math.sin(u * 7 + ph + 1.7 * Math.sin(v * 3 - ph + sd));
          const w2 = Math.sin(v * 9 - ph + 1.3 * Math.sin(u * 4 + ph + sd));
          const w3 = Math.sin((u + v) * 5 + 2 * ph);
          const n = clamp01(0.5 + (w1 + w2 + 0.5 * w3) / 5);
          const vig = 1 - 0.8 * ((u - 0.5) ** 2 + (v - 0.5) ** 2);
          // Çoğunlukla koyu (seyrek . ve :), arada parlayan ince şeritler: odak öndeki portre ve yazıda kalır.
          const b = (0.025 + 0.42 * n ** 4) * vig;
          const col = lerp(pal.a, pal.c, 0.5 + 0.5 * w3);
          const o = (j * fc + i) * 4;
          img.data[o] = col[0] * b * 2.2;
          img.data[o + 1] = col[1] * b * 2.2;
          img.data[o + 2] = col[2] * b * 2.2;
          img.data[o + 3] = 255;
        }
      }
      x.putImageData(img, 0, 0);
      return c;
    }

    /** Sahneyi fc×fr çözünürlükte RGB olarak üretir. */
    function sceneData(t) {
      const big = canvasLib.createCanvas(fc * SS, fr * SS);
      const b = big.getContext('2d');
      b.imageSmoothingEnabled = true;
      b.drawImage(background(t), 0, 0, fc * SS, fr * SS);
      b.save();
      b.scale((fc * SS) / W, (fr * SS) / H);
      for (const op of ops) op(b, t);
      b.restore();
      const small = canvasLib.createCanvas(fc, fr);
      const s = small.getContext('2d');
      s.imageSmoothingEnabled = true;
      s.imageSmoothingQuality = 'high';
      s.drawImage(big, 0, 0, fc, fr);
      return s.getImageData(0, 0, fc, fr).data;
    }

    /** Tek kareyi çizer (t: döngü evresi). */
    S.render = (ctx, t = 0) => {
      ctx.fillStyle = BG;
      ctx.fillRect(0, 0, W, H);
      const data = sceneData(t);

      const layer = canvasLib.createCanvas(W * 2, H * 2);
      const c = layer.getContext('2d');
      c.scale(2, 2);
      c.font = `${F}px "Press Start 2P"`;
      c.textBaseline = 'top';
      for (let j = 0; j < fr; j++) {
        const gy = Math.floor(((j + 0.5) * F) / CH);
        for (let i = 0; i < fc; i++) {
          const gx = Math.floor(((i + 0.5) * F) / CW);
          if (reserved[gy * cols + gx]) continue;
          const o = (j * fc + i) * 4;
          const r = data[o];
          const g = data[o + 1];
          const bb = data[o + 2];
          const lum = (r * 0.299 + g * 0.587 + bb * 0.114) / 255;
          const ch = RAMP[Math.min(RAMP.length - 1, Math.round(lum ** 0.8 * (RAMP.length - 1)))];
          if (ch === ' ') continue;
          const m = Math.max(r, g, bb, 1);
          const k = (255 / m) * (0.4 + 0.6 * lum);
          c.fillStyle = `rgb(${(r * k) | 0},${(g * k) | 0},${(bb * k) | 0})`;
          c.fillText(ch, i * F, j * F);
        }
      }

      // Hafif parlama: ASCII katmanının bulanık kopyası altta.
      ctx.save();
      ctx.globalAlpha = 0.45;
      ctx.filter = 'blur(2.5px)';
      ctx.drawImage(layer, 0, 0, W, H);
      ctx.restore();
      ctx.drawImage(layer, 0, 0, W, H);

      // Terminal ızgarası (okunacak yazılar)
      ctx.textBaseline = 'alphabetic';
      ctx.textAlign = 'left';
      cells.forEach((cell, i) => {
        if (!cell) return;
        ctx.font = `${FS}px ${cell.bold ? '"JetBrains Mono Bold"' : '"JetBrains Mono"'}`;
        ctx.fillStyle = cell.accent ? rgba(AMBER) : rgba(TEXT, cell.tone);
        ctx.fillText(cell.ch, (i % cols) * CW, Math.floor(i / cols) * CH + ASC);
      });
    };

    S.png = (scale = 2, t = 0.15) => {
      const canvas = canvasLib.createCanvas(Math.round(W * scale), Math.round(H * scale));
      const ctx = canvas.getContext('2d');
      ctx.scale(scale, scale);
      S.render(ctx, t);
      return canvas.toBuffer('image/png');
    };

    /** Kesintisiz döngülü GIF (t: 0 → 1). Palet ilk kareden 256 renk. */
    S.gif = ({ frames = 16, step = 80, scale = 1.25 } = {}) => {
      const { GIFEncoder, quantize, applyPalette } = require('gifenc');
      const w = Math.round(W * scale);
      const hh = Math.round(H * scale);
      const canvas = canvasLib.createCanvas(w, hh);
      const ctx = canvas.getContext('2d');
      const enc = GIFEncoder();
      let palette;
      for (let f = 0; f < frames; f++) {
        ctx.setTransform(scale, 0, 0, scale, 0, 0);
        S.render(ctx, f / frames);
        const { data } = ctx.getImageData(0, 0, w, hh);
        palette ??= quantize(data, 256);
        enc.writeFrame(applyPalette(data, palette), w, hh, { palette: f === 0 ? palette : undefined, delay: step, repeat: 0 });
      }
      enc.finish();
      return Buffer.from(enc.bytes());
    };

    return S;
  }

  return { screen, hash, CW, CH };
};
