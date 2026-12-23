const { SlashCommandBuilder } = require('discord.js');
const poro = require('../features/poro');
const { traits, accessories } = require('../features/poro-state');
const data = new SlashCommandBuilder().setName('poro').setDescription('Poro’ya bak, soru çöz ve savaş');
for (const [name, description] of Object.entries({
  rehber: 'Bakımı, savaş hamlelerini ve eşyaları öğren',
  savas: 'Düşman seç veya süren savaşı aç',
  canta: 'Ekipmanı ve demirciyi aç',
  beceriler: 'Beceri puanlarını gör ve harca',
  oyun: 'Soru çöz: 2 kurabiye ve 5 XP kazan',
  hedefler: 'Ortak günlük hedefleri gör',
  dolap: 'Aksesuar seç',
  durum: 'Poro’nun güncel durumunu gör',
  besle: 'Bir kurabiye ver',
  oyna: 'Kartopu oyna',
  sev: 'Poro’yu sev',
  temizle: 'Tüylerini tara',
  uyut: 'Poro’yu iki saat uyut',
  macera: 'Macera koşullarını ve ödülünü gör',
  odul: 'Ortak kavanoza günlük 5 kurabiye ekle',
  siralama: 'Bakım sıralamasını gör',
  kur: 'Poro panelini kur veya onar (yetkili)',
})) data.addSubcommand((s) => s.setName(name).setDescription(description));
data.addSubcommand((s) => s.setName('ayarla').setDescription('Poro’nun adını, huyunu ve aksesuarını değiştir (yetkili)')
  .addStringOption((o) => o.setName('isim').setDescription('Poro’nun adı').setMinLength(1).setMaxLength(24))
  .addStringOption((o) => o.setName('huy').setDescription('Huy bakım bonuslarını değiştirir').addChoices(...Object.entries(traits).map(([value, name]) => ({ name, value }))))
  .addStringOption((o) => o.setName('aksesuar').setDescription('Macerayla açılmış görünüm').addChoices(...Object.entries(accessories).map(([value, name]) => ({ name, value })))));
module.exports = { category: 'Eğlence', data, execute: poro.execute };
