const { ActionRowBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
const ui = require('../utils/ui');
const { needed } = require('./leveling');

const rules = [
  ['Eleştiri', 'Çizim paylaşan kişi yorum istiyor mu, önce sor. Eleştirini çizime yönelt, çizerine değil.'],
  ['Eser ve izin', 'Başkasının işini paylaşmadan önce izin al ve kaynağını ekle. Taslakları izinsiz düzenleme veya bir modele yükleme.'],
  ['Özel alan', 'Özel konuşmaları, ekran görüntülerini ve kişisel bilgileri izinsiz paylaşma. Yanıt alamadığın bir DM’de ısrar etme.'],
  ['Sohbet', 'Mesajı ilgili kanala bir kez gönder. Toplu etiket, izinsiz reklam ve davet bağlantısı gönderme.'],
  ['Güvenlik', 'Taciz, nefret söylemi, tehdit, cinsel içerik ve grafik şiddet yasak. Sorun yaşarsan mesaj bağlantısını yetkililere özelden ilet.'],
];

function rewards(g, guild) {
  if (g.settings.levelDisabled) return [];
  return Object.entries(g.levelRoles).filter(([, id]) => guild.roles.cache.has(id));
}

function progress(i, g) {
  const { level = 0, xp = 0 } = g.levels[i.user.id] ?? {};
  const next = rewards(g, i.guild).find(([threshold]) => Number(threshold) > level);
  const lines = [i.member.premiumSinceTimestamp ? 'Boost desteğinle çekilişlerde iki biletin var.' : 'Çekilişlerde bir biletin var.'];
  if (!g.settings.levelDisabled) lines.push(`Seviye **${level}** · ${ui.num(xp)} / ${ui.num(needed(level))} XP`);
  if (next) lines.push(`Sıradaki rol: <@&${next[1]}> · ${next[0]}. seviye`);
  const open = new ButtonBuilder().setCustomId('c:home').setStyle(ButtonStyle.Secondary).setLabel('Koleksiyon ve ödüller');
  return { components: [new ActionRowBuilder().addComponents(open)], embeds: [ui.panel({ title: 'Ayrıcalıklarım', description: lines.join('\n'), color: 0xff9fbb })], allowedMentions: { parse: [] } };
}

function guide(i, g) {
  const links = [];
  for (const [label, base] of [['Instagram', 'https://www.instagram.com/'], ['TikTok', 'https://www.tiktok.com/@']]) {
    const handle = i.options.getString(label.toLowerCase())?.trim().replace(/^@/, '');
    if (!handle) continue;
    if (!/^[a-z0-9_]+(?:\.[a-z0-9_]+)*$/i.test(handle)) return { error: `${label} için bağlantı yerine kullanıcı adını yaz.` };
    links.push(new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel(`${label} · @${handle}`).setURL(base + handle));
  }
  const levels = rewards(g, i.guild);
  const fields = [];
  if (levels.length) fields.push({ name: 'Seviye ödülleri', value: levels.slice(0, 12).map(([lvl, id]) => `\`${lvl}\`  <@&${id}>`).join('\n') + (levels.length > 12 ? '\nSıradaki rolünü aşağıdan kontrol et.' : '') });
  fields.push({ name: 'Koleksiyon ödülleri', value: `${g.settings.levelDisabled ? '' : '5, 20 ve 45. seviyelerde, ayrıca '}3, 6, 12 ve 15 farklı ruh keşfettiğinde \`/koleksiyon\` ile Wishlet alabilirsin.` });
  if (g.settings.sush.channels.studio) fields.push({ name: 'Çizim atölyesi', value: 'Günün fikri için `/atolye konu` yaz. Haftada üç farklı gün katılırsan 300 Wishlet kazanırsın.' });
  fields.push({ name: 'Boost', value: 'Çekilişe bir kez katılman yeterli. Çekiliş bittiğinde sunucuyu destekliyorsan iki biletle katılırsın.' });
  fields.push({ name: 'Dilek dükkânı', value: `Renkler <#${g.settings.sush.channels.market}> kanalında. İlk ruhun için \`/adopt\`, takas için \`/trade\` yaz.` });
  const buttons = [new ButtonBuilder().setCustomId('w:perks').setLabel('Ayrıcalıklarım').setStyle(ButtonStyle.Secondary)];
  if (i.guild.roles.cache.has(g.settings.ticketRole)) buttons.push(new ButtonBuilder().setCustomId('t:open').setLabel('Destek talebi aç').setStyle(ButtonStyle.Secondary));
  return {
    embeds: [
      ui.panel({ title: 'Sush ୨୧ Kural kitabı', color: 0xff9fbb, fields: rules.map(([name, value]) => ({ name, value })) }),
      ui.panel({ title: 'Ayrıcalıklar', color: 0xe484aa, fields }),
    ],
    components: [new ActionRowBuilder().addComponents(...buttons, ...links)],
    allowedMentions: { parse: [] },
  };
}

module.exports = { guide, progress };
