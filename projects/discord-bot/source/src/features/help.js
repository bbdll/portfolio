const { ActionRowBuilder, StringSelectMenuBuilder } = require('discord.js');
const ui = require('../utils/ui');

const CATEGORY_ORDER = ['Dilekler', 'Atölye', 'Kurulum', '5v5', 'J2C', 'Guard', 'Moderasyon', 'Otomod', 'Ticket', 'Kayıt', 'Seviye', 'Ekonomi', 'Çekiliş', 'Araçlar', 'Eğlence', 'Sohbet', 'Ayarlar'];

const BLURBS = {
  Atölye: 'Günün konusunu gör, çizimini sergile ve defterini yönet',
  Dilekler: 'Ruh sahiplen, arkadaşlarınla takas et ve renk topla',
  '5v5': 'LoL için /register ile sıraya gir; Valorant ve genel lobiler, ELO sıralaması',
  J2C: 'Kendi odanızı kuran ses kanalları',
  Guard: 'Kanal, rol, bot ve raid koruması, güvenli liste',
  Kurulum: 'Tek komutla sunucu kurulumu',
  Moderasyon: 'Ban, atma, susturma, uyarı, kanal yönetimi',
  Otomod: 'Küfür, bağlantı, spam ve etiket filtreleri',
  Ticket: 'Destek talebi sistemi ve kayıtları',
  Kayıt: 'Üye kayıt ve doğrulama',
  Seviye: 'Mesaj ve ses seviyesi, rol ödülleri',
  Ekonomi: 'Bakiye, günlük ödül, market, oyunlar',
  Çekiliş: 'Butonlu çekiliş sistemi',
  Sohbet: 'Özel mesajda sohbet eden yapay zekâ arkadaşı (18+)',
  Araçlar: 'Anket, hatırlatıcı, bilgi komutları, duyuru',
  Eğlence: 'Zar, tkm, ship ve daha fazlası',
  Ayarlar: 'Log, karşılama, otorol ve diğer ayarlar',
};

function grouped(client) {
  const map = new Map();
  for (const cmd of client.commands.values()) {
    const cat = cmd.category ?? 'Araçlar';
    if (!map.has(cat)) map.set(cat, []);
    map.get(cat).push(cmd);
  }
  // Tek adımlık komutlar (ör. /register) alt komutlu yönetim komutlarından önce görünsün.
  const hasSubs = (cmd) => (cmd.data.toJSON().options ?? []).some((o) => o.type === 1);
  for (const cmds of map.values()) cmds.sort((a, b) => Number(hasSubs(a)) - Number(hasSubs(b)));
  return [...map.entries()].sort(([a], [b]) => {
    const ia = CATEGORY_ORDER.indexOf(a);
    const ib = CATEGORY_ORDER.indexOf(b);
    return (ia === -1 ? 99 : ia) - (ib === -1 ? 99 : ib);
  });
}

function lines(cmd) {
  const json = cmd.data.toJSON();
  const subs = (json.options ?? []).filter((o) => o.type === 1);
  if (!subs.length) return [`\`/${json.name}\` ${json.description}`];
  return subs.map((s) => `\`/${json.name} ${s.name}\` ${s.description}`);
}

function menu(client, selected) {
  return new ActionRowBuilder().addComponents(
    new StringSelectMenuBuilder()
      .setCustomId('h:cat')
      .setPlaceholder('Bir kategori seçin')
      .addOptions([
        { label: 'Ana sayfa', value: 'home', description: 'Genel bakış', default: selected === 'home' },
        ...grouped(client).map(([cat, cmds]) => ({
          label: cat,
          value: cat,
          description: `${BLURBS[cat] ?? ''}`.slice(0, 100) || `${cmds.length} komut`,
          default: selected === cat,
        })),
      ]),
  );
}

function homeEmbed(client) {
  const groups = grouped(client);
  return ui.panel({
    title: client.user.displayName,
    description: 'Menüden bir kategori seç.',
    thumbnail: client.user.displayAvatarURL({ size: 256 }),
    fields: [
      { name: 'Dilekler', value: '`/adopt` · `/roll` · `/profile` · `/koleksiyon` · `/gift` · `/trade` · `/makeawish` · `/market liste`' },
      { name: 'Atölye', value: '`/atolye konu` · `/atolye ekle` · `/atolye sergi` · `/atolye defter`' },
      { name: 'Oynamak için', value: 'LoL maçı `/register` · seviye kartı `/rank` · bakiye `/bakiye`' },
      { name: 'Yöneticiler için', value: '`/kurulum` · `/5v5 kur` · `/guard durum` · `/ayarlar goster`' },
      { name: 'Kategoriler', value: groups.map(([cat]) => cat).join(' · ') },
    ],
  });
}

function categoryEmbed(client, category) {
  const cmds = grouped(client).find(([c]) => c === category)?.[1] ?? [];
  return ui.panel({
    title: category,
    description: `${BLURBS[category] ?? ''}\n\n${cmds.flatMap(lines).join('\n')}`.trim(),
  });
}

module.exports = {
  prefix: 'h',
  CATEGORY_ORDER,
  BLURBS,
  homePayload: (client) => ({ embeds: [homeEmbed(client)], components: [menu(client, 'home')] }),
  async select(interaction) {
    const value = interaction.values[0];
    const client = interaction.client;
    return interaction.update({
      embeds: [value === 'home' ? homeEmbed(client) : categoryEmbed(client, value)],
      components: [menu(client, value)],
    });
  },
};
