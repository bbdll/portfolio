const { ChannelType, SlashCommandBuilder } = require('discord.js');
const partners = require('../features/partners');

const textChannel = (option, name, description) => option.setName(name).setDescription(description)
  .addChannelTypes(ChannelType.GuildText).setRequired(true);

const handlers = { ayarla: partners.configure, basvur: partners.submit, durum: partners.status };

module.exports = {
  category: 'Araçlar',
  data: new SlashCommandBuilder()
    .setName('partner')
    .setDescription('Sunucular arası partnerlik başvuruları')
    .addSubcommand((s) => s.setName('basvur').setDescription('Sunucunuz için partnerlik başvurusu yapın')
      .addStringOption((o) => o.setName('davet').setDescription('Sunucunun Discord davet linki').setRequired(true).setMaxLength(200))
      .addStringOption((o) => o.setName('tanitim').setDescription('Sunucunuz hakkında kısa bir tanıtım').setRequired(true).setMaxLength(1500)))
    .addSubcommand((s) => s.setName('durum').setDescription('Son partnerlik başvurunuzun durumunu görün'))
    .addSubcommand((s) => s.setName('ayarla').setDescription('Partnerlik kanallarını ve inceleme rolünü ayarla')
      .addChannelOption((o) => textChannel(o, 'inceleme', 'Başvuruların gönderileceği özel yetkili kanalı'))
      .addChannelOption((o) => textChannel(o, 'yayin', 'Onaylanan partner ilanlarının yayımlanacağı kanal'))
      .addRoleOption((o) => o.setName('yetkili').setDescription('Başvuruları onaylayabilecek rol'))),
  execute: (i) => handlers[i.options.getSubcommand()](i),
};
