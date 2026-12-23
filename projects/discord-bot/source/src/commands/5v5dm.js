const { SlashCommandBuilder, PermissionFlagsBits: P } = require('discord.js');
const broadcast = require('../features/broadcast');
module.exports = {
  category: '5v5',
  data: new SlashCommandBuilder().setName('5v5dm').setDescription('5v5 kaydı olan sunucu üyelerine özel mesaj hazırlar')
    .setDefaultMemberPermissions(P.ManageGuild)
    .addStringOption(o => o.setName('mesaj').setDescription('Kayıtlı oyunculara gönderilecek mesaj').setRequired(true).setMaxLength(1500)),
  execute: i => broadcast.preview(i, 'registered'),
};
