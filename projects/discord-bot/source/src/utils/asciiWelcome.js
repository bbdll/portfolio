/**
 * ASCII hoş geldin kartı: kartın tamamı renkli ASCII. Sahnede üyenin profil fotoğrafı, büyük isim ve avatarın tonlarında akan arka plan
 * var; hepsi karakterlere çevrilir. Küçük bilgiler terminal yazısıyla üstte. Varsayılan olarak kesintisiz döngülü GIF
 * (BRAND_ANIMATED=false: PNG). Tüm stillerde kullanılır (WELCOME_STYLE=card: stilin kendi kartı). Motor: term.js.
 */
const { brand } = require('../config');

module.exports = (core) => {
  const { loadAvatar, fmt, available } = core;
  if (!available()) return null;
  const T = require('./term')(core);

  return async function welcome({ name, avatarUrl, server, count }) {
    const img = await loadAvatar(avatarUrl);
    const S = T.screen(92, 20, { seed: T.hash(name), img });
    S.text(3, 1, '> yeni üye', { tone: 0.7 });
    S.text(88, 1, `#${fmt(count)}`, { accent: true, align: 'right' });
    S.portrait(3, 3, 34, 15, img);

    const x0 = 41;
    const w = 92 - x0 - 3;
    S.text(x0, 5, 'sunucuya katıldı', { tone: 0.6 });
    if (!S.big(x0, 6, w, 6, name)) S.text(x0, 9, name, { bold: true, max: w });
    S.text(x0, 14, String(server).toLocaleLowerCase('tr-TR'), { tone: 0.75, max: w });
    S.text(x0, 15, `üye #${fmt(count)}`, { tone: 0.55 });
    S.put(x0, 17, '>', { tone: 0.7 });
    S.put(x0 + 2, 17, '█', { accent: true });

    return brand.animated ? S.gif() : S.png();
  };
};
