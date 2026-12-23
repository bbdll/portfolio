const { SlashCommandBuilder } = require('discord.js');
const pager = require('../features/pager');
module.exports = {
  category: '5v5',
  data: new SlashCommandBuilder().setName('lpleaderboard').setDescription('Sunucu içi LoL 5v5 LP sıralaması, rütbeler ve kazanma oranları'),
  execute: i => pager.reply(i, 'lp', 'lol'),
};
