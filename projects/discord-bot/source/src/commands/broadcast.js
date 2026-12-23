const { SlashCommandBuilder, PermissionFlagsBits: P } = require('discord.js');
const broadcast = require('../features/broadcast');
module.exports = {
  category: 'Araçlar',
  data: new SlashCommandBuilder().setName('dmall').setDescription('Sunucu üyelerine aynı özel mesajı gönderir; önce önizleme gösterir')
    .setDefaultMemberPermissions(P.ManageGuild)
    .addStringOption((o) => o.setName('mesaj').setDescription('Örnek: LoL flex için 5. kişi lazım, gelen var mı?').setRequired(true).setMaxLength(1500)),
  execute: broadcast.preview,
};
