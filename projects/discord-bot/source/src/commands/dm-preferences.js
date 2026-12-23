const { SlashCommandBuilder } = require('discord.js');
const preferences = require('../utils/dm-preferences');
module.exports = [
 ['dmdisable', '/dmall mesajlarını kapat', true],
 ['dmenable', '/dmall mesajlarını yeniden aç', false],
].map(([name, description, disabled]) => ({
 category: 'Araçlar',
 dm: true,
 global: true,
 data: new SlashCommandBuilder().setName(name).setDescription(description),
 async execute(i) {
  preferences.setDisabled(i.user.id, disabled);
  return i.reply({
   content: disabled
    ? '/dmall kapalı. 5v5 çağrıları ve görev bildirimleri açık kalır. Tüm sunucularda geçerli. Açmak için /dmenable. Komut cevapları devam eder.'
    : '/dmall açık. Kapatmak için /dmdisable.',
   ...(i.guildId ? { flags: 64 } : {}),
   allowedMentions: { parse: [] },
  });
 },
}));
