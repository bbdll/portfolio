/**
 * Ortak tasarım dili: sade ve doğal.
 *  - Durum mesajları (başarılı / hata / uyarı) etiketsiz, tek cümlelik düz embed'dir.
 *  - Başlık varsa kategori etiketi gösterilmez; alt bilgi (footer) yalnızca anlamlıysa (case no, sayfa gibi) konur.
 *  - Emoji sadece işlevsel yerlerde (takım rengi, madalya).
 */
const { EmbedBuilder } = require('discord.js');
const { colors } = require('../config');

let brand = { name: 'Bot', iconURL: null };

function setBrand(user) {
  brand = { name: user.displayName ?? user.username, iconURL: user.displayAvatarURL() };
}

const getBrand = () => brand;
const footer = (extra) => ({ text: extra ? `${brand.name}  •  ${extra}` : brand.name, iconURL: brand.iconURL ?? undefined });

/** Standart panel embed'i. category yalnızca başlık yoksa küçük bir üst etiket olarak görünür. */
function panel({ category, title, description, color = colors.accent, thumbnail, image, fields, footerText, timestamp } = {}) {
  const e = new EmbedBuilder().setColor(color);
  if (category && !title) e.setAuthor({ name: category });
  if (title) e.setTitle(title);
  if (description) e.setDescription(description);
  if (thumbnail) e.setThumbnail(thumbnail);
  if (image) e.setImage(image);
  if (fields?.length) e.addFields(fields);
  if (footerText) e.setFooter({ text: footerText });
  if (timestamp) e.setTimestamp(timestamp === true ? new Date() : timestamp);
  return e;
}

/** Etiketsiz, tek cümlelik durum embed'i. Anlam, cümlenin kendisiyle verilir. */
const plain = (text) => new EmbedBuilder().setColor(colors.accent).setDescription(text);
const ok = plain;
const fail = plain;
const warn = plain;
const info = plain;

/** ▰▰▰▰▱▱▱▱ tarzı ilerleme çubuğu. */
function bar(ratio, size = 12) {
  const filled = Math.max(0, Math.min(size, Math.round(ratio * size)));
  return '▰'.repeat(filled) + '▱'.repeat(size - filled);
}

const num = (n) => Number(n).toLocaleString('tr-TR');
const mention = (id) => `<@${id}>`;
const code = (text) => `\`${text}\``;

/** "Etiket   değer" biçiminde hizalı satırlar (ince gri alt metin için -# kullanılır). */
const subtext = (text) => `-# ${text}`;

module.exports = { setBrand, getBrand, footer, panel, ok, fail, warn, info, bar, num, mention, code, subtext };
