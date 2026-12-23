/**
 * "Webcore" görsel stili (BRAND_STYLE=webcore): 1995–2005 erken internetine nostalji. Yıldızlı masaüstü zemini, 3D kenarlı gri
 * pencereler (başlık çubuğu, adres satırı, durum çubuğu), HTML tabloları, mavi altı çizili linkler, ziyaretçi sayacı, segmentli
 * yükleme barı, parıltılı (glitter) yazı, 88×31 rozetler ve "under construction" şeridi. Belirli bir işletim sistemi ya da tarayıcının
 * logosu, duvar kâğıdı ya da simgesi kullanılmaz; hepsi kodla çizilir.
 *
 * Hoş geldin ve level up kartları animasyonlu GIF (kayan marquee, parlayan yıldızlar, yanıp sönen NEW!); BRAND_ANIMATED=false: PNG.
 */
const path = require('node:path');
const { brand } = require('../config');

module.exports = (core) => {
  const { canvasLib, make, loadAvatar, fmt, available } = core;
  if (!available()) return {};

  const dir = path.join(__dirname, '..', '..', 'assets', 'fonts');
  // Arayüz yazısı Inter (dönemin Tahoma/Verdana'sı yerine). Piksel font yalnızca rakam ve sabit ASCII etiketlerde: Press Start 2P
  // büyük İ ve Ö'yü yanlış çiziyor, Pixelify Sans'ta 5/S, B/G, Z/2 karışıyor.
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-Regular.ttf'), 'WC Sans');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-SemiBold.ttf'), 'WC Sans Semi');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'Inter-ExtraBold.ttf'), 'WC Sans Heavy');
  canvasLib.GlobalFonts.registerFromPath(path.join(dir, 'PressStart2P-Regular.ttf'), 'WC Pixel');

  const FONT = { ui: '"WC Sans"', bold: '"WC Sans Semi"', heavy: '"WC Sans Heavy"', pix: '"WC Pixel"' };
  const C = {
    face: '#c0c0c0',
    light: '#ffffff',
    shadow: '#808080',
    dark: '#0a0a0a',
    title1: '#000080',
    title2: '#1084d0',
    link: '#0000ee',
    visited: '#551a8b',
    red: '#ff2a2a',
    yellow: '#ffff00',
    lime: '#39ff14',
    green: '#008a00',
  };
  const TAU = Math.PI * 2;

  /* ------------------------------- yardımcılar ------------------------------- */

  function rng(seed = 1) {
    let s = seed >>> 0 || 1;
    return () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296;
  }
  const hash = (str) => [...String(str)].reduce((h, c) => (Math.imul(h, 31) + c.codePointAt(0)) >>> 0, 7);

  function font(ctx, f, size) {
    ctx.font = `${size}px ${FONT[f]}`;
  }

  /** Metin çizer, genişliği döner. max verilirse sığana kadar küçültür, yine sığmazsa "…" ile keser. */
  function text(ctx, value, x, y, { f = 'ui', size = 14, color = '#000', align = 'left', max, min = 9 } = {}) {
    let v = String(value);
    let s = size;
    font(ctx, f, s);
    if (max) {
      while (ctx.measureText(v).width > max && s > min) font(ctx, f, --s);
      if (ctx.measureText(v).width > max) {
        while (v.length > 1 && ctx.measureText(`${v}…`).width > max) v = v.slice(0, -1);
        v = `${v}…`;
      }
    }
    ctx.textAlign = align;
    ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = color;
    ctx.fillText(v, x, y);
    return ctx.measureText(v).width;
  }

  /** Klasik 3D kenar: dışarı (kabarık) ya da içeri (gömük). */
  function bevel(ctx, x, y, w, h, inset = false) {
    const [tl, br, tl2, br2] = inset ? [C.shadow, C.light, C.dark, C.face] : [C.light, C.dark, C.face, C.shadow];
    ctx.fillStyle = tl;
    ctx.fillRect(x, y, w, 1);
    ctx.fillRect(x, y, 1, h);
    ctx.fillStyle = br;
    ctx.fillRect(x, y + h - 1, w, 1);
    ctx.fillRect(x + w - 1, y, 1, h);
    ctx.fillStyle = tl2;
    ctx.fillRect(x + 1, y + 1, w - 2, 1);
    ctx.fillRect(x + 1, y + 1, 1, h - 2);
    ctx.fillStyle = br2;
    ctx.fillRect(x + 1, y + h - 2, w - 2, 1);
    ctx.fillRect(x + w - 2, y + 1, 1, h - 2);
  }

  function button(ctx, x, y, w, h, label, { focus = false } = {}) {
    ctx.fillStyle = C.face;
    ctx.fillRect(x, y, w, h);
    bevel(ctx, x, y, w, h);
    if (focus) {
      ctx.strokeStyle = C.dark;
      ctx.setLineDash([1, 1]);
      ctx.lineWidth = 1;
      ctx.strokeRect(x + 4.5, y + 4.5, w - 9, h - 9);
      ctx.setLineDash([]);
    }
    text(ctx, label, x + w / 2, y + h / 2 + 5, { align: 'center', size: 14 });
  }

  /** Pencere: gri gövde, gradyan başlık çubuğu, [_][□][×]. İçerik alanının sınırlarını döner. */
  function win(ctx, x, y, w, h, title, { buttons = 3, status } = {}) {
    ctx.fillStyle = C.face;
    ctx.fillRect(x, y, w, h);
    bevel(ctx, x, y, w, h);
    const g = ctx.createLinearGradient(x, 0, x + w, 0);
    g.addColorStop(0, C.title1);
    g.addColorStop(1, C.title2);
    ctx.fillStyle = g;
    ctx.fillRect(x + 3, y + 3, w - 6, 22);
    text(ctx, title, x + 10, y + 19, { f: 'bold', size: 14, color: '#fff', max: w - 100 });
    ['close', 'max', 'min'].slice(0, buttons).forEach((kind, i) => {
      const bx = x + w - 23 - i * 20;
      const by = y + 6;
      ctx.fillStyle = C.face;
      ctx.fillRect(bx, by, 17, 15);
      bevel(ctx, bx, by, 17, 15);
      ctx.fillStyle = C.dark;
      if (kind === 'min') ctx.fillRect(bx + 4, by + 10, 7, 2);
      if (kind === 'max') {
        ctx.fillRect(bx + 3, by + 2, 10, 2);
        ctx.strokeStyle = C.dark;
        ctx.lineWidth = 1;
        ctx.strokeRect(bx + 3.5, by + 3.5, 9, 7);
      }
      if (kind === 'close') {
        ctx.strokeStyle = C.dark;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.moveTo(bx + 4.5, by + 3.5);
        ctx.lineTo(bx + 11.5, by + 10.5);
        ctx.moveTo(bx + 11.5, by + 3.5);
        ctx.lineTo(bx + 4.5, by + 10.5);
        ctx.stroke();
      }
    });
    let bottom = y + h - 6;
    if (status) {
      ctx.fillStyle = C.face;
      bevel(ctx, x + 4, y + h - 26, w - 8, 22, true);
      text(ctx, status, x + 12, y + h - 10, { size: 13, max: w - 40 });
      bottom = y + h - 30;
    }
    return { x: x + 6, y: y + 30, w: w - 12, h: bottom - (y + 30) };
  }

  /** Yıldızlı masaüstü zemini: koyu lacivert → mor, döşenmiş yıldızlar (t ile parıldar). */
  function desktop(ctx, W, H, t = 0, seed = 1) {
    const g = ctx.createLinearGradient(0, 0, W * 0.3, H);
    g.addColorStop(0, '#0b0838');
    g.addColorStop(1, '#2a0f5e');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, H);
    // ince nokta ızgarası
    ctx.fillStyle = 'rgba(255,255,255,0.06)';
    for (let y = 8; y < H; y += 16) for (let x = 8; x < W; x += 16) ctx.fillRect(x, y, 1, 1);
    const r = rng(seed);
    const n = Math.round((W * H) / 2600);
    for (let i = 0; i < n; i++) {
      const x = r() * W;
      const y = r() * H;
      const ph = r();
      const big = r() < 0.18;
      const a = 0.35 + 0.65 * Math.abs(Math.sin((t + ph) * TAU));
      const col = r() < 0.25 ? '255,240,140' : r() < 0.5 ? '170,230,255' : '255,255,255';
      if (big) sparkle(ctx, x, y, 5, a, col);
      else {
        ctx.fillStyle = `rgba(${col},${a})`;
        ctx.fillRect(Math.round(x), Math.round(y), 2, 2);
      }
    }
  }

  /** Dört köşeli parıltı yıldızı. */
  function sparkle(ctx, x, y, r, a = 1, col = '255,255,255') {
    ctx.fillStyle = `rgba(${col},${a})`;
    ctx.beginPath();
    ctx.moveTo(x, y - r);
    ctx.quadraticCurveTo(x, y, x + r, y);
    ctx.quadraticCurveTo(x, y, x, y + r);
    ctx.quadraticCurveTo(x, y, x - r, y);
    ctx.quadraticCurveTo(x, y, x, y - r);
    ctx.fill();
    ctx.fillRect(x - 0.5, y - 0.5, 1, 1);
  }

  /** Parıltılı yazı: kayan pembe-beyaz-camgöbeği-sarı gradyan, siyah kontur, üstünde parıldayan yıldızlar. */
  function glitter(ctx, value, x, y, { size = 40, max, t = 0, seed = 1, align = 'left' } = {}) {
    let s = size;
    font(ctx, 'heavy', s);
    if (max) while (ctx.measureText(value).width > max && s > 14) font(ctx, 'heavy', --s);
    let v = String(value);
    if (max && ctx.measureText(v).width > max) {
      while (v.length > 1 && ctx.measureText(`${v}…`).width > max) v = v.slice(0, -1);
      v = `${v}…`;
    }
    const w = ctx.measureText(v).width;
    const x0 = align === 'center' ? x - w / 2 : x;
    const g = ctx.createLinearGradient(x0 - w * t, 0, x0 + w * (2 - t), 0);
    ['#ff7ad9', '#ffffff', '#7af0ff', '#fff27a', '#ff7ad9', '#ffffff', '#7af0ff', '#fff27a', '#ff7ad9'].forEach((c, i, arr) => g.addColorStop(i / (arr.length - 1), c));
    ctx.textAlign = 'left';
    ctx.textBaseline = 'alphabetic';
    ctx.lineJoin = 'round';
    ctx.lineWidth = Math.max(3, s / 9);
    ctx.strokeStyle = '#1a0033';
    ctx.strokeText(v, x0, y);
    ctx.fillStyle = g;
    ctx.fillText(v, x0, y);
    const r = rng(seed);
    for (let i = 0; i < 7; i++) {
      const ph = r();
      sparkle(ctx, x0 + r() * w, y - r() * s * 0.75, 3 + r() * 4, Math.max(0, Math.sin((t + ph) * TAU)));
    }
    return { w, size: s };
  }

  /** Ziyaretçi sayacı: siyah kutularda yeşil haneler. */
  function counter(ctx, x, y, n, { digits = 6, cell = 20, color = C.lime } = {}) {
    const str = String(Math.max(0, Math.floor(n))).padStart(digits, '0');
    bevel(ctx, x - 2, y - 2, str.length * cell + 4, cell * 1.4 + 4, true);
    [...str].forEach((d, i) => {
      const cx = x + i * cell;
      ctx.fillStyle = '#050505';
      ctx.fillRect(cx, y, cell - 1, cell * 1.4);
      ctx.fillStyle = 'rgba(255,255,255,0.08)';
      ctx.fillRect(cx, y + cell * 0.7, cell - 1, 1);
      text(ctx, d, cx + cell / 2, y + cell * 1.08, { f: 'pix', size: Math.max(8, Math.round((cell * 0.6) / 4) * 4), color, align: 'center' });
    });
    return str.length * cell + 4;
  }

  /** Segmentli yükleme barı (gömük kutu, mavi bloklar). */
  function progress(ctx, x, y, w, h, ratio) {
    ctx.fillStyle = '#fff';
    ctx.fillRect(x, y, w, h);
    bevel(ctx, x, y, w, h, true);
    const seg = 10;
    const n = Math.floor((w - 6) / (seg + 2));
    const full = Math.round(Math.max(0, Math.min(1, ratio)) * n);
    ctx.fillStyle = C.title1;
    for (let i = 0; i < full; i++) ctx.fillRect(x + 3 + i * (seg + 2), y + 3, seg, h - 6);
  }

  /** Mavi altı çizili link. */
  function link(ctx, value, x, y, { size = 15, max, color = C.link, f = 'ui' } = {}) {
    const w = text(ctx, value, x, y, { size, max, color, f });
    ctx.fillStyle = color;
    ctx.fillRect(x, y + 2, w, 1);
    return w;
  }

  /** 88×31 rozet: iki satır, renkli zemin. */
  function badge(ctx, x, y, top, bottom, [bg, fg] = ['#000', '#fff']) {
    ctx.fillStyle = bg;
    ctx.fillRect(x, y, 88, 31);
    ctx.strokeStyle = 'rgba(255,255,255,0.6)';
    ctx.lineWidth = 1;
    ctx.strokeRect(x + 0.5, y + 0.5, 87, 30);
    text(ctx, top, x + 44, y + 13, { f: 'pix', size: top.length > 10 ? 6 : 8, color: fg, align: 'center', max: 84, min: 6 });
    text(ctx, bottom, x + 44, y + 25, { f: 'bold', size: 11, color: fg, align: 'center', max: 82 });
  }

  /** Yanıp sönen kırmızı etiket (NEW!, HOT!). */
  function newTag(ctx, x, y, on = true, label = 'NEW!') {
    if (!on) return;
    ctx.fillStyle = C.red;
    ctx.fillRect(x, y, 40, 16);
    text(ctx, label, x + 20, y + 12, { f: 'pix', size: 8, color: C.yellow, align: 'center' });
  }

  /** "Under construction" sarı-siyah şerit. */
  function stripes(ctx, x, y, w, h, t = 0) {
    ctx.save();
    ctx.beginPath();
    ctx.rect(x, y, w, h);
    ctx.clip();
    ctx.fillStyle = '#ffd400';
    ctx.fillRect(x, y, w, h);
    ctx.fillStyle = '#111';
    const off = (t * 24) % 24;
    for (let i = -h; i < w + h; i += 24) {
      ctx.beginPath();
      ctx.moveTo(x + i + off, y + h);
      ctx.lineTo(x + i + off + 12, y + h);
      ctx.lineTo(x + i + off + 12 + h, y);
      ctx.lineTo(x + i + off + h, y);
      ctx.fill();
    }
    ctx.restore();
  }

  /** Gömük çerçeveli kare avatar (fotoğraf yoksa baş harf). */
  function photo(ctx, img, name, x, y, s) {
    ctx.fillStyle = '#fff';
    ctx.fillRect(x, y, s, s);
    bevel(ctx, x - 2, y - 2, s + 4, s + 4, true);
    if (img) {
      const sq = Math.min(img.width, img.height);
      ctx.drawImage(img, (img.width - sq) / 2, (img.height - sq) / 2, sq, sq, x, y, s, s);
    } else {
      const g = ctx.createLinearGradient(x, y, x + s, y + s);
      g.addColorStop(0, '#7af0ff');
      g.addColorStop(1, '#ff7ad9');
      ctx.fillStyle = g;
      ctx.fillRect(x, y, s, s);
      text(ctx, [...String(name).trim()][0]?.toLocaleUpperCase('tr-TR') ?? '?', x + s / 2, y + s * 0.68, { f: 'bold', size: s * 0.5, color: '#fff', align: 'center' });
    }
  }

  /** Adres satırına uygun, ASCII küçük harf alan adı. */
  const slug = (s) =>
    String(s)
      .toLocaleLowerCase('tr-TR')
      .replace(/ç/g, 'c')
      .replace(/ğ/g, 'g')
      .replace(/ı/g, 'i')
      .replace(/ö/g, 'o')
      .replace(/ş/g, 's')
      .replace(/ü/g, 'u')
      .replace(/[^a-z0-9]+/g, '')
      .slice(0, 24) || 'sunucu';

  /** HTML tablosu: 3D kenarlı başlık satırı, beyaz/açık mor satırlar. */
  function table(ctx, x, y, w, cols, rowsData, { rowH = 34, head = 24, headBg } = {}) {
    ctx.fillStyle = C.face;
    ctx.fillRect(x - 3, y - 3, w + 6, head + rowsData.length * rowH + 6);
    bevel(ctx, x - 3, y - 3, w + 6, head + rowsData.length * rowH + 6, true);
    let cx = x;
    cols.forEach((c) => {
      ctx.fillStyle = headBg ?? C.face;
      ctx.fillRect(cx, y, c.w, head);
      bevel(ctx, cx, y, c.w, head);
      text(ctx, c.label, c.align === 'right' ? cx + c.w - 8 : cx + 8, y + 17, { f: 'bold', size: 13, align: c.align ?? 'left', max: c.w - 12, color: headBg ? '#fff' : '#000' });
      cx += c.w;
    });
    rowsData.forEach((cells, r) => {
      const ry = y + head + r * rowH;
      ctx.fillStyle = r % 2 ? '#eeeaff' : '#ffffff';
      ctx.fillRect(x, ry, w, rowH);
      ctx.fillStyle = '#d0d0d0';
      ctx.fillRect(x, ry + rowH - 1, w, 1);
      let cx2 = x;
      cols.forEach((c, i) => {
        cells[i]?.(cx2, ry, c.w, rowH);
        cx2 += c.w;
      });
    });
    return head + rowsData.length * rowH;
  }

  /** Animasyonlu GIF: draw(ctx, t) her kare için; kesintisiz döngü. */
  function gif(W, H, draw, { frames = 12, step = 90, scale = 2 } = {}) {
    const { GIFEncoder, quantize, applyPalette } = require('gifenc');
    const w = Math.round(W * scale);
    const h = Math.round(H * scale);
    const canvas = canvasLib.createCanvas(w, h);
    const ctx = canvas.getContext('2d');
    const enc = GIFEncoder();
    let palette;
    for (let f = 0; f < frames; f++) {
      ctx.setTransform(scale, 0, 0, scale, 0, 0);
      draw(ctx, f / frames);
      const { data } = ctx.getImageData(0, 0, w, h);
      palette ??= quantize(data, 256);
      enc.writeFrame(applyPalette(data, palette), w, h, { palette: f === 0 ? palette : undefined, delay: step, repeat: 0 });
    }
    enc.finish();
    return Buffer.from(enc.bytes());
  }

  /** Tek kare PNG ya da (animated ve brand.animated ise) GIF. */
  function out(W, H, draw, { animated = false, ...o } = {}) {
    if (animated && brand.animated) return gif(W, H, draw, o);
    const { canvas, ctx } = make(W, H);
    draw(ctx, 0.2);
    return canvas.toBuffer('image/png');
  }

  /* ------------------------------------- kartlar ------------------------------------- */

  async function welcome({ name, avatarUrl, server, count }) {
    const img = await loadAvatar(avatarUrl);
    const W = 760;
    const H = 400;
    const seed = hash(name);
    // Marquee her döngüde tek bir "~*~ HOŞ GELDİN" birimi kayar (~100 px/sn); daha uzun metin döngüyü ya hızlandırır ya da GIF'i büyütür.
    const marquee = '~*~ HOŞ GELDİN ';
    return out(
      W,
      H,
      (ctx, t) => {
        desktop(ctx, W, H, t, seed);
        const a = win(ctx, 24, 18, W - 48, H - 36, 'hosgeldin.html', { status: `Bitti · ${fmt(count)}. ziyaretçi` });
        // adres satırı
        text(ctx, 'Adres', a.x + 4, a.y + 17, { size: 13 });
        ctx.fillStyle = '#fff';
        ctx.fillRect(a.x + 50, a.y + 2, a.w - 54, 22);
        bevel(ctx, a.x + 50, a.y + 2, a.w - 54, 22, true);
        text(ctx, `http://www.${slug(server)}.net/hosgeldin.html`, a.x + 58, a.y + 18, { size: 13, max: a.w - 70 });
        // sayfa alanı: siyah, yıldızlı
        const p = { x: a.x, y: a.y + 30, w: a.w, h: a.h - 30 };
        ctx.save();
        ctx.beginPath();
        ctx.rect(p.x, p.y, p.w, p.h);
        ctx.clip();
        ctx.fillStyle = '#000';
        ctx.fillRect(p.x, p.y, p.w, p.h);
        const r = rng(seed + 7);
        for (let i = 0; i < 90; i++) {
          const ph = r();
          ctx.fillStyle = `rgba(255,255,255,${0.2 + 0.6 * Math.abs(Math.sin((t + ph) * TAU))})`;
          ctx.fillRect(Math.round(p.x + r() * p.w), Math.round(p.y + r() * p.h), 1, 1);
        }
        // marquee
        font(ctx, 'heavy', 13);
        const mw = ctx.measureText(marquee).width;
        const mx = p.x - t * mw;
        ctx.fillStyle = '#1a0040';
        ctx.fillRect(p.x, p.y, p.w, 22);
        for (let k = 0; k * mw < p.w + mw; k++) text(ctx, marquee, mx + k * mw, p.y + 16, { f: 'heavy', size: 13, color: C.yellow });
        ctx.restore();

        photo(ctx, img, name, p.x + 22, p.y + 40, 150);
        text(ctx, 'benim fotom :)', p.x + 97, p.y + 210, { size: 12, color: '#9a9aff', align: 'center' });

        const x0 = p.x + 200;
        const maxW = p.x + p.w - x0 - 20;
        text(ctx, 'sayfama hoş geldin', x0, p.y + 54, { size: 15, color: '#7af0ff' });
        const g = glitter(ctx, name, x0, p.y + 104, { size: 44, max: maxW - 50, t, seed });
        newTag(ctx, Math.min(x0 + g.w + 10, p.x + p.w - 46), p.y + 70, Math.floor(t * 4) % 2 === 0);
        link(ctx, String(server).toLocaleLowerCase('tr-TR'), x0, p.y + 134, { size: 15, max: maxW, color: '#6fa8ff' });
        text(ctx, 'sen bu sayfanın ziyaretçisisin no:', x0, p.y + 168, { size: 13, color: '#ccc' });
        counter(ctx, x0, p.y + 178, count, { digits: Math.max(6, String(count).length) });
        [['ONLINE', '24/7', ['#003b8e', '#fff']], ['BEST VIEWED', '800×600', ['#000', C.lime]], ['5v5', 'ARENA', ['#8e0040', C.yellow]]].forEach(([top, bottom, colors], i) =>
          badge(ctx, x0 + i * 96, p.y + 228, top, bottom, colors),
        );
      },
      { animated: true, frames: 16, step: 100 },
    );
  }

  async function rank({ name, avatarUrl, level, xp, need, position, totalXp, messages, voiceMin }) {
    const img = await loadAvatar(avatarUrl);
    const W = 760;
    const H = 320;
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(name));
      const a = win(ctx, 20, 16, W - 40, H - 32, `profil - ${name}`, { status: `Sunucu sıralaması: #${fmt(position)}` });
      photo(ctx, img, name, a.x + 14, a.y + 14, 132);
      const x0 = a.x + 168;
      const right = a.x + a.w - 14;
      text(ctx, name, x0, a.y + 40, { f: 'bold', size: 30, max: right - x0 - 120 });
      text(ctx, 'Seviye', right, a.y + 22, { size: 13, align: 'right' });
      text(ctx, String(level), right, a.y + 56, { f: 'pix', size: 28, align: 'right', color: C.title1 });
      const ratio = need ? xp / need : 0;
      text(ctx, `XP yükleniyor... %${Math.round(ratio * 100)}`, x0, a.y + 76, { size: 13 });
      progress(ctx, x0, a.y + 84, right - x0, 22, ratio);
      text(ctx, `${fmt(xp)} / ${fmt(need)} XP`, x0, a.y + 124, { size: 13, color: '#333' });
      text(ctx, 'Kalan süre: hesaplanıyor...', right, a.y + 124, { size: 13, color: '#555', align: 'right' });
      // fieldset
      const fy = a.y + 142;
      ctx.strokeStyle = C.shadow;
      ctx.strokeRect(x0 + 0.5, fy + 0.5, right - x0, 70);
      ctx.strokeStyle = C.light;
      ctx.strokeRect(x0 + 1.5, fy + 1.5, right - x0, 70);
      ctx.fillStyle = C.face;
      ctx.fillRect(x0 + 10, fy - 8, 92, 16);
      text(ctx, 'İstatistikler', x0 + 14, fy + 5, { size: 13 });
      [
        ['Toplam XP', fmt(totalXp)],
        ['Mesaj', fmt(messages)],
        ['Ses', `${fmt(voiceMin)} dk`],
      ].forEach(([k, v], i) => {
        const cx = x0 + 16 + i * ((right - x0 - 16) / 3);
        text(ctx, k, cx, fy + 32, { size: 13, color: '#333' });
        text(ctx, v, cx, fy + 56, { f: 'bold', size: 18, max: (right - x0) / 3 - 20 });
      });
    });
  }

  async function profile({ name, avatarUrl, games }) {
    const img = await loadAvatar(avatarUrl);
    const shown = games.slice(0, 3);
    const W = 760;
    const H = 190 + Math.max(1, shown.length) * 34 + (shown.length ? 24 : 0);
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(name));
      const a = win(ctx, 20, 16, W - 40, H - 32, '5v5 profil');
      photo(ctx, img, name, a.x + 14, a.y + 14, 84);
      text(ctx, name, a.x + 116, a.y + 48, { f: 'bold', size: 28, max: a.w - 140 });
      link(ctx, shown.length ? 'maç geçmişi' : 'henüz maç oynanmadı', a.x + 116, a.y + 76, { size: 14 });
      if (!shown.length) return;
      const tx = a.x + 14;
      const tw = a.w - 28;
      const cols = [
        { label: 'Oyun', w: tw * 0.2 },
        { label: 'Tier', w: tw * 0.18 },
        { label: 'ELO', w: tw * 0.14, align: 'right' },
        { label: 'W / L', w: tw * 0.16, align: 'right' },
        { label: 'Win rate', w: tw * 0.14, align: 'right' },
        { label: 'Son 5', w: tw * 0.18 },
      ];
      table(
        ctx,
        tx,
        a.y + 112,
        tw,
        cols,
        shown.map((gm) => {
          const total = gm.wins + gm.losses;
          const form = (gm.form ?? []).slice(-5);
          return [
            (x, y, w, h) => text(ctx, gm.name, x + 8, y + h / 2 + 5, { f: 'bold', size: 15, max: w - 12 }),
            (x, y, w, h) => text(ctx, gm.tier.label ?? gm.tier.name, x + 8, y + h / 2 + 5, { size: 14, max: w - 12, color: C.visited }),
            (x, y, w, h) => text(ctx, fmt(gm.elo), x + w - 8, y + h / 2 + 5, { f: 'bold', size: 15, align: 'right' }),
            (x, y, w, h) => text(ctx, `${gm.wins}W ${gm.losses}L`, x + w - 8, y + h / 2 + 5, { size: 14, align: 'right' }),
            (x, y, w, h) => text(ctx, `%${total ? Math.round((gm.wins / total) * 100) : 0}`, x + w - 8, y + h / 2 + 5, { size: 14, align: 'right' }),
            (x, y, w, h) => {
              if (!form.length) return text(ctx, '—', x + 8, y + h / 2 + 5, { size: 14, color: '#777' });
              form.forEach((r, k) => {
                ctx.fillStyle = r === 'W' ? C.green : C.red;
                ctx.fillRect(x + 8 + k * 18, y + h / 2 - 7, 14, 14);
                text(ctx, r, x + 15 + k * 18, y + h / 2 + 4, { f: 'pix', size: 8, color: '#fff', align: 'center' });
              });
            },
          ];
        }),
      );
    });
  }

  async function leaderboard({ category, title, rows, page = 1, pages = 1 }) {
    const W = 700;
    const ROW = 38;
    const H = 180 + Math.max(1, rows.length) * ROW;
    const avatars = await Promise.all(rows.map((r) => loadAvatar(r.avatarUrl)));
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(title));
      const a = win(ctx, 18, 14, W - 36, H - 28, `${category} - ${title}`, { status: pages > 1 ? `Sayfa ${page} / ${pages}` : 'Bitti' });
      text(ctx, title, a.x + 12, a.y + 34, { f: 'bold', size: 24, max: a.w - 24 });
      if (!rows.length) return text(ctx, 'Bomboş. Daha kimse kasmamış.', a.x + 12, a.y + 70, { size: 15 });
      const tx = a.x + 12;
      const tw = a.w - 24;
      table(
        ctx,
        tx,
        a.y + 50,
        tw,
        [
          { label: '#', w: 44 },
          { label: 'Oyuncu', w: tw - 44 - 150 },
          { label: rows[0].unit ?? 'Puan', w: 150, align: 'right' },
        ],
        rows.map((row, i) => [
          (x, y, w, h) => (row.rank === 1 ? sparkle(ctx, x + 20, y + h / 2, 9, 1, '255,200,0') : text(ctx, String(row.rank), x + 10, y + h / 2 + 6, { f: 'pix', size: 12 })),
          (x, y, w, h) => {
            photo(ctx, avatars[i], row.name, x + 8, y + 5, h - 10);
            const lw = link(ctx, row.name, x + h + 6, y + h / 2 + (row.sub ? 0 : 5), { size: 15, max: w - h - 20, color: row.rank === 1 ? C.visited : C.link });
            if (row.sub) text(ctx, row.sub, x + h + 6, y + h / 2 + 14, { size: 11, color: '#555', max: w - h - 20 });
            if (row.rank === 1) newTag(ctx, Math.min(x + h + 14 + lw, x + w - 44), y + 3, true, 'HOT!');
          },
          (x, y, w, h) => text(ctx, row.main, x + w - 8, y + h / 2 + 5, { f: 'bold', size: 16, align: 'right', max: w - 12 }),
        ]),
        { rowH: ROW },
      );
    });
  }

  async function matchResult({ category, title, subtitle, winner, teams, phase = 'result' }) {
    const W = 820;
    const n = Math.max(teams.A.length, teams.B.length);
    const ROW = 34;
    const H = 186 + n * ROW + (subtitle ? 20 : 0);
    const avA = await Promise.all(teams.A.map((p) => loadAvatar(p.avatarUrl)));
    const avB = await Promise.all(teams.B.map((p) => loadAvatar(p.avatarUrl)));
    const msg = phase === 'start' ? 'Maç başladı.' : winner ? `Team ${winner} kazandı.` : 'Maç bitti.';
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(title));
      const a = win(ctx, 18, 14, W - 36, H - 28, `${category} - ${title}`, { status: msg });
      text(ctx, title, a.x + 12, a.y + 32, { f: 'bold', size: 24, max: a.w - 24 });
      if (subtitle) text(ctx, subtitle, a.x + 12, a.y + 52, { size: 13, color: '#333', max: a.w - 24 });
      const top = a.y + (subtitle ? 68 : 48);
      const colW = (a.w - 24 - 40) / 2;
      ['A', 'B'].forEach((key, i) => {
        const x = a.x + 12 + i * (colW + 40);
        const won = phase === 'result' && winner === key;
        const list = teams[key];
        const avs = i ? avB : avA;
        table(
          ctx,
          x,
          top,
          colW,
          [
            { label: `Team ${key}${won ? '  WINNER' : ''}`, w: colW - 140 },
            { label: 'ELO', w: phase === 'start' ? 140 : 80, align: 'right' },
            ...(phase === 'start' ? [] : [{ label: '±', w: 60, align: 'right' }]),
          ],
          list.map((p, r) => [
            (cx, y, w, h) => {
              photo(ctx, avs[r], p.name, cx + 6, y + 4, h - 8);
              link(ctx, p.name, cx + h + 2, y + h / 2 + (phase === 'start' && p.role ? 0 : 5), { size: 14, max: w - h - 10 });
              if (phase === 'start' && p.role) text(ctx, p.role, cx + h + 2, y + h / 2 + 13, { size: 11, color: '#555' });
            },
            (cx, y, w, h) => text(ctx, fmt(p.elo), cx + w - 8, y + h / 2 + 5, { size: 14, align: 'right' }),
            ...(phase === 'start' ? [] : [(cx, y, w, h) => text(ctx, `${p.delta >= 0 ? '+' : '-'}${Math.abs(p.delta)}`, cx + w - 8, y + h / 2 + 5, { f: 'bold', size: 14, align: 'right', color: p.delta >= 0 ? C.green : C.red })]),
          ]),
          { rowH: ROW, headBg: won ? C.green : undefined },
        );
      });
      if (phase === 'start') text(ctx, 'VS', a.x + a.w / 2, top + 24 + (n * ROW) / 2 + 6, { f: 'pix', size: 16, align: 'center', color: C.red });
    });
  }

  /** Level up: "GG!" açılır penceresi. Animasyonda yıldızlar parıldar, OK butonunun odağı yanıp söner. */
  async function levelUp({ name, avatarUrl, level, reward }) {
    const img = await loadAvatar(avatarUrl);
    const W = 680;
    const H = 300;
    return out(
      W,
      H,
      (ctx, t) => {
        desktop(ctx, W, H, t, hash(name));
        const dw = 520;
        const dh = 230;
        const dx = (W - dw) / 2;
        const dy = (H - dh) / 2;
        const a = win(ctx, dx, dy, dw, dh, 'GG!', { buttons: 1 });
        // simge: büyük parıltı yıldızı
        sparkle(ctx, a.x + 46, a.y + 50, 30, 1, '255,210,0');
        sparkle(ctx, a.x + 46, a.y + 50, 16, 1, '255,255,255');
        const r = rng(hash(name));
        for (let i = 0; i < 5; i++) {
          const ph = r();
          sparkle(ctx, a.x + 14 + r() * 64, a.y + 14 + r() * 76, 4, Math.max(0, Math.sin((t + ph) * TAU)), '255,255,255');
        }
        const x0 = a.x + 98;
        const maxW = a.w - 110 - 74;
        text(ctx, name, x0, a.y + 30, { f: 'bold', size: 20, max: maxW });
        text(ctx, `Level ${level} oldun.`, x0, a.y + 56, { size: 16, max: maxW });
        if (reward) text(ctx, `Yeni rol: ${reward}`, x0, a.y + 80, { size: 14, color: C.visited, max: maxW });
        photo(ctx, img, name, a.x + a.w - 70, a.y + 12, 58);
        progress(ctx, x0, a.y + 98, a.w - 110, 20, 1);
        text(ctx, 'PC\'yi yeniden başlatmana gerek yok.', x0, a.y + 140, { size: 13, color: '#333', max: a.w - 110 });
        button(ctx, a.x + a.w / 2 - 50, a.y + a.h - 40, 100, 30, 'OK', { focus: Math.floor(t * 4) % 2 === 0 });
      },
      { animated: true, frames: 12, step: 110 },
    );
  }

  async function wallet({ name, avatarUrl, balance, position, streak, currency = 'Gold' }) {
    const img = await loadAvatar(avatarUrl);
    const W = 680;
    const H = 250;
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(name));
      const a = win(ctx, 18, 14, W - 36, H - 28, `cüzdan - ${name}`, { status: streak > 0 ? `${streak} günlük seri` : `Sıralama: #${fmt(position)}` });
      photo(ctx, img, name, a.x + 14, a.y + 14, 110);
      const x0 = a.x + 146;
      text(ctx, name, x0, a.y + 34, { f: 'bold', size: 22, max: a.w - 160 });
      text(ctx, `Bakiye (${currency})`, x0, a.y + 62, { size: 13, color: '#333' });
      const digits = Math.min(12, Math.max(6, String(Math.floor(balance)).length));
      counter(ctx, x0, a.y + 72, balance, { digits, cell: Math.min(30, Math.floor((a.w - 170) / digits)), color: C.yellow });
      text(ctx, `Sıralama: #${fmt(position)}`, x0, a.y + 140, { size: 13 });
      badge(ctx, a.x + a.w - 102, a.y + 14, 'SECURE', 'güven bana', ['#004d1a', C.lime]);
    });
  }

  async function companionCard({ name, style, stage, closeness, from, to, streak, days, messages, hasNotes }) {
    const W = 700;
    const H = 300;
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(name));
      const a = win(ctx, 18, 14, W - 36, H - 28, `${name} - durum`, { status: hasNotes ? 'Notlar kayıtlı' : 'Not yok' });
      photo(ctx, null, name, a.x + 14, a.y + 14, 120);
      const x0 = a.x + 156;
      const right = a.x + a.w - 14;
      text(ctx, style, x0, a.y + 20, { size: 13, color: C.visited, max: right - x0 });
      glitter(ctx, name, x0, a.y + 58, { size: 32, max: right - x0, t, seed: hash(name) });
      text(ctx, `Yakınlık: ${stage}`, x0, a.y + 86, { f: 'bold', size: 15, max: right - x0 });
      progress(ctx, x0, a.y + 94, right - x0, 20, to === null ? 1 : (closeness - from) / (to - from));
      text(ctx, to === null ? `${fmt(closeness)} puan · en yüksek seviye` : `${fmt(closeness)} / ${fmt(to)} puan`, x0, a.y + 132, { size: 13, color: '#333' });
      [
        ['Birlikte', `${days} gün`],
        ['Seri', `${streak} gün`],
        ['Mesaj', fmt(messages)],
      ].forEach(([k, v], i) => {
        const cx = x0 + i * ((right - x0) / 3);
        text(ctx, k, cx, a.y + 160, { size: 13, color: '#333' });
        text(ctx, v, cx, a.y + 182, { f: 'bold', size: 17, max: (right - x0) / 3 - 10 });
      });
    });
  }

  const bannerCache = new Map();

  /** Panel başlığı: pencere içinde parıltılı başlık, rozetler ve "under construction" şeridi. */
  function banner({ category, title, subtitle, split }) {
    const key = JSON.stringify([category, title, subtitle, split]);
    if (bannerCache.has(key)) return bannerCache.get(key);
    const W = 900;
    const H = 260;
    const png = out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(title));
      const a = win(ctx, 18, 14, W - 36, H - 28, `${String(category).toLocaleLowerCase('tr-TR')}.html`);
      ctx.fillStyle = '#000';
      ctx.fillRect(a.x, a.y, a.w, a.h);
      stripes(ctx, a.x, a.y + a.h - 14, a.w, 14, t);
      glitter(ctx, title, a.x + 24, a.y + 84, { size: 54, max: a.w - 260, t, seed: hash(title) });
      if (subtitle) text(ctx, subtitle, a.x + 24, a.y + 120, { size: 16, color: '#7af0ff', max: a.w - 260 });
      link(ctx, 'düğmeler aşağıda ↓', a.x + 24, a.y + 150, { size: 15, color: '#6fa8ff' });
      const bx = a.x + a.w - 110;
      (split
        ? [['TEAM', 'A', ['#003b8e', '#fff']], ['TEAM', 'B', ['#8e0040', C.yellow]], ['5v5', 'ARENA', ['#000', C.lime]]]
        : [['ONLINE', '24/7', ['#003b8e', '#fff']], ['BEST VIEWED', '800×600', ['#000', C.lime]], ['HAND', 'MADE', ['#8e0040', C.yellow]]]
      ).forEach(([tp, bt, cl], i) => badge(ctx, bx, a.y + 14 + i * 40, tp, bt, cl));
    });
    bannerCache.set(key, png);
    return png;
  }

  /** Bot profil fotoğrafı: yıldızlı zeminde tel kafes piksel dünya ve parıltılar. 128 px'te de okunur. */
  function logo(size = 512) {
    const L = 128;
    const low = canvasLib.createCanvas(L, L);
    const ctx = low.getContext('2d');
    ctx.scale(L / 512, L / 512);
    desktop(ctx, 512, 512, 0.2, 5);
    const cx = 256;
    const cy = 256;
    const R = 170;
    const g = ctx.createRadialGradient(cx - 60, cy - 70, 10, cx, cy, R);
    g.addColorStop(0, '#7af0ff');
    g.addColorStop(0.6, '#1084d0');
    g.addColorStop(1, '#000080');
    ctx.fillStyle = g;
    ctx.beginPath();
    ctx.arc(cx, cy, R, 0, TAU);
    ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,0.85)';
    ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.arc(cx, cy, R, 0, TAU);
    ctx.stroke();
    ctx.lineWidth = 4;
    for (const k of [-0.6, -0.3, 0, 0.3, 0.6]) {
      ctx.beginPath();
      ctx.ellipse(cx, cy + k * R, Math.sqrt(1 - k * k) * R, Math.sqrt(1 - k * k) * R * 0.18, 0, 0, TAU);
      ctx.stroke();
    }
    for (const k of [0.25, 0.6, 0.9]) {
      ctx.beginPath();
      ctx.ellipse(cx, cy, R * k, R, 0, 0, TAU);
      ctx.stroke();
    }
    sparkle(ctx, cx + 150, cy - 150, 46, 1, '255,240,140');
    sparkle(ctx, cx - 160, cy + 140, 26, 1, '255,255,255');
    const canvas = canvasLib.createCanvas(size, size);
    const out2 = canvas.getContext('2d');
    out2.imageSmoothingEnabled = false;
    out2.drawImage(low, 0, 0, size, size);
    return canvas.toBuffer('image/png');
  }

  function brandBanner({ name, tagline }) {
    const W = 680;
    const H = 240;
    return out(W, H, (ctx, t) => {
      desktop(ctx, W, H, t, hash(name));
      const a = win(ctx, 18, 14, W - 36, H - 28, `${slug(name)}.html`);
      ctx.fillStyle = '#000';
      ctx.fillRect(a.x, a.y, a.w, a.h);
      stripes(ctx, a.x, a.y + a.h - 12, a.w, 12, t);
      glitter(ctx, name, a.x + 22, a.y + 80, { size: 50, max: a.w - 150, t, seed: hash(name) });
      const parts = String(tagline)
        .split(/\s*[•·|]\s*/)
        .filter(Boolean)
        .slice(0, 4);
      // eski site menüsü: [ 5v5 | Özel Odalar | ... ]
      let lx = a.x + 22;
      const lmax = a.x + a.w - 130;
      lx += text(ctx, '[ ', lx, a.y + 120, { size: 14, color: '#ccc' });
      parts.forEach((p, i) => {
        if (i) lx += text(ctx, ' | ', lx, a.y + 120, { size: 14, color: '#ccc' });
        lx += link(ctx, p, lx, a.y + 120, { size: 14, color: '#6fa8ff', max: Math.max(30, lmax - lx - 20) });
      });
      text(ctx, ' ]', lx, a.y + 120, { size: 14, color: '#ccc' });
      badge(ctx, a.x + a.w - 106, a.y + 20, 'ONLINE', '24/7', ['#003b8e', '#fff']);
      badge(ctx, a.x + a.w - 106, a.y + 60, 'HAND', 'MADE', ['#8e0040', C.yellow]);
    });
  }

  return { rank, welcome, profile, leaderboard, matchResult, levelUp, wallet, companionCard, banner, logo, brandBanner };
};
