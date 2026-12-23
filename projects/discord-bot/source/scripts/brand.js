/** `npm run brand`: marka görsellerini assets/brand altına yazar (Developer Portal'a elle yüklemek isterseniz). */
const fs = require('node:fs');
const path = require('node:path');
const cards = require('../src/utils/cards');
const config = require('../src/config');

if (!cards.available()) {
  console.error('Görsel motor (canvas) yüklenemedi.');
  process.exit(1);
}
const dir = path.join(__dirname, '..', 'assets', 'brand');
fs.mkdirSync(dir, { recursive: true });
fs.writeFileSync(path.join(dir, 'avatar.png'), cards.logo(512));
fs.writeFileSync(path.join(dir, 'banner.png'), cards.brandBanner({ name: process.argv[2] || 'Bot', tagline: config.brand.tagline }));
console.log(`Yazıldı: ${path.join(dir, 'avatar.png')}\nYazıldı: ${path.join(dir, 'banner.png')}`);
