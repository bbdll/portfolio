const { SlashCommandBuilder } = require('discord.js');
const missions = require('../features/missions');
const duration = (o) => o.setName('sure').setDescription('Tur süresi, dakika (varsayılan 60)').setMinValue(5).setMaxValue(180);
module.exports = [
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder().setName('görevses').setDescription('Bulunduğun ses kanalındaki herkese gizli görev ve hedef dağıtır').addIntegerOption(duration),
    execute: missions.start,
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder().setName('görev').setDescription('Gizli görev gecesi')
      .addSubcommand((s) => s.setName('baslat').setDescription('Ses kanalındaki kişilere gizli görev dağıtır').addIntegerOption(duration))
      .addSubcommand((s) => s.setName('durum').setDescription('Gizli görevini ve tamamla / pas geç butonlarını yalnızca sana gösterir'))
      .addSubcommand((s) => s.setName('onaylar').setDescription('Seninle tamamlandığı söylenen görevi onayla veya reddet'))
      .addSubcommand(s => s.setName('ifsa').setDescription('Bir oyuncunun görevini tahmin et; tur başına 2 hakkın var')
        .addUserOption(o => o.setName('oyuncu').setDescription('Görevini tahmin ettiğin kişi').setRequired(true))
        .addStringOption(o => o.setName('tahmin').setDescription('Sence görevi ne?').setMinLength(10).setMaxLength(200).setRequired(true)))
      .addSubcommand(s => s.setName('liste').setDescription('Yetkili: aktif turlardaki bütün görevleri özel olarak gösterir'))
      .addSubcommand(s => s.setName('ifsalar').setDescription('Yetkili: sıradaki ifşa tahminini değerlendir'))
      .addSubcommand(s => s.setName('ayarla').setDescription('Yetkili: oyuncuya yeni ve benzersiz görev ver')
        .addUserOption(o => o.setName('oyuncu').setDescription('Görevi değişecek kişi').setRequired(true))
        .addStringOption(o => o.setName('metin').setDescription('Boş bırakırsan havuzdan yeni görev seçilir').setMinLength(10).setMaxLength(140)))
      .addSubcommand(s => s.setName('islem').setDescription('Yetkili: görevi ifşa edilmiş, iptal veya tamamlanmış işaretle')
        .addUserOption(o => o.setName('oyuncu').setDescription('İşlem yapılacak kişi').setRequired(true))
        .addStringOption(o => o.setName('durum').setDescription('Yeni görev durumu').setRequired(true).addChoices(
          {name:'İfşa edildi',value:'ifsa'}, {name:'İptal et',value:'iptal'}, {name:'Tamamlandı',value:'tamamlandi'})))
      .addSubcommand((s) => s.setName('bitir').setDescription('Turu bitirir; başka kanalda kullanırsan sonuçları yalnızca sana gösterir')),
    execute: missions.command,
  },
];
