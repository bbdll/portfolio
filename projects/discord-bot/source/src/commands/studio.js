const { SlashCommandBuilder } = require('discord.js');
const studio = require('../features/studio');

module.exports = {
  category: 'Atölye',
  data: new SlashCommandBuilder().setName('atolye').setDescription('Günün çizim konusu ve haftalık sergi')
    .addSubcommand(s => s.setName('konu').setDescription('Bugünün çizim fikrini ve kısa alıştırmasını göster'))
    .addSubcommand(s => s.setName('ekle').setDescription('Bugünkü çizimini yedi günlük sergiye ekle')
      .addStringOption(o => o.setName('mesaj').setDescription('Atölye kanalındaki kendi çiziminin Discord mesaj bağlantısı').setRequired(true).setMaxLength(160))
      .addBooleanOption(o => o.setName('geribildirim').setDescription('Üyeler çiziminde öne çıkan bir özelliği seçebilsin. Varsayılan: kapalı.')))
    .addSubcommand(s => s.setName('sergi').setDescription('Son yedi günün eserlerini gez'))
    .addSubcommand(s => s.setName('defter').setDescription('Eserlerini ve geri bildirimlerini gör, sergi izinlerini değiştir'))
    .addSubcommand(s => s.setName('pano').setDescription('Sunucu sahibi: bu metin kanalında atölye panosunu kur veya güncelle')),
  execute: studio.execute,
};
